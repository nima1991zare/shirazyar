import re
import uuid
from datetime import datetime, timezone
from pathlib import Path

from sqlalchemy import select
from sqlalchemy.orm import Session

from shirazyar.models import (
    AdminAudit,
    AnalyticsEvent,
    Destination,
    Entitlement,
    PurchaseAudit,
    RemoteConfig,
)
from shirazyar.security import password_hasher
from shirazyar.seed import import_seed


def test_health(client):
    assert client.get("/health/live").json() == {"status": "ok"}
    assert client.get("/health/ready").json() == {"status": "ready"}


def test_registration_does_not_reissue_token(client):
    payload = {"installation_id": "installation-00000002"}
    first = client.post("/api/v1/users/register", json=payload)
    second = client.post("/api/v1/users/register", json=payload)
    assert first.status_code == 201
    assert second.status_code == 409


def test_sync_uses_optimistic_version(client, registered):
    _, headers = registered
    updated = client.put(
        "/api/v1/users/me/sync",
        headers=headers,
        json={"version": 0, "state": {"saved": [1]}},
    )
    conflict = client.put(
        "/api/v1/users/me/sync",
        headers=headers,
        json={"version": 0, "state": {"saved": [2]}},
    )
    assert updated.json() == {"version": 1, "state": {"saved": [1]}}
    assert conflict.status_code == 409
    assert client.get("/api/v1/users/me/sync", headers=headers).json()["state"] == {
        "saved": [1]
    }


def test_unverified_content_is_not_public(client, app):
    with Session(app.state.engine) as db:
        db.add_all(
            [
                Destination(
                    slug="hidden",
                    name="Hidden",
                    latitude=1,
                    longitude=1,
                    categories=[],
                    source_urls=[],
                    verification_status="unverified",
                    is_published=True,
                ),
                Destination(
                    slug="visible",
                    name="Visible",
                    latitude=2,
                    longitude=2,
                    categories=["culture"],
                    source_urls=[],
                    verification_status="verified",
                    is_published=True,
                ),
            ]
        )
        db.commit()
    response = client.get("/api/v1/destinations")
    assert response.status_code == 200
    assert [row["slug"] for row in response.json()] == ["visible"]


def test_myket_fails_closed_and_is_idempotent(client, app, registered):
    _, headers = registered
    headers["Idempotency-Key"] = "purchase-attempt-1"
    payload = {
        "product_id": "shirazyar_pro_lifetime",
        "purchase_token": "provider-token-value",
        "original_json": '{"packageName":"ir.nimazare.shirazyar","productId":"shirazyar_pro_lifetime","purchaseState":0,"token":"provider-token-value"}',
        "signature": "not-a-real-signature-value",
    }
    first = client.post("/api/v1/purchases/myket/verify", headers=headers, json=payload)
    second = client.post(
        "/api/v1/purchases/myket/verify", headers=headers, json=payload
    )
    assert first.status_code == 503
    assert second.status_code == 503
    assert first.json() == second.json()
    assert first.json()["verified"] is False
    with Session(app.state.engine) as db:
        audits = db.scalars(select(PurchaseAudit)).all()
        assert len(audits) == 1
        assert audits[0].status == "error"
        assert audits[0].failure_code == "provider_not_configured"
        assert audits[0].purchase_token_hash != payload["purchase_token"]
        assert db.scalar(select(Entitlement)) is None


def test_idempotency_key_cannot_change_payload(client, registered):
    _, headers = registered
    headers["Idempotency-Key"] = "purchase-attempt-2"
    first = client.post(
        "/api/v1/purchases/myket/verify",
        headers=headers,
        json={
            "product_id": "shirazyar_pro_lifetime",
            "purchase_token": "token-value-one",
            "original_json": '{"purchaseState":0,"test":true}',
            "signature": "not-a-real-signature-one",
        },
    )
    second = client.post(
        "/api/v1/purchases/myket/verify",
        headers=headers,
        json={
            "product_id": "shirazyar_pro_lifetime",
            "purchase_token": "token-value-two",
            "original_json": '{"purchaseState":0,"test":true}',
            "signature": "not-a-real-signature-two",
        },
    )
    assert first.status_code == 503
    assert second.status_code == 409


def test_analytics_deduplicates_client_event(client, app, registered):
    _, headers = registered
    event_id = str(uuid.uuid4())
    payload = {
        "events": [
            {
                "client_event_id": event_id,
                "name": "screen.view",
                "properties": {"screen": "home"},
                "occurred_at": datetime.now(timezone.utc).isoformat(),
            }
        ]
    }
    assert (
        client.post("/api/v1/analytics/events", headers=headers, json=payload).json()[
            "accepted"
        ]
        == 1
    )
    result = client.post("/api/v1/analytics/events", headers=headers, json=payload)
    assert result.json() == {"accepted": 0, "duplicates": 1}
    with Session(app.state.engine) as db:
        assert len(db.scalars(select(AnalyticsEvent)).all()) == 1


def test_seed_is_quarantined_as_unverified(client, app):
    seed_path = Path(__file__).parents[1] / "seed" / "destinations.json"
    with Session(app.state.engine) as db:
        assert import_seed(seed_path, db) == 3
        rows = db.scalars(select(Destination)).all()
        assert all(
            row.verification_status == "unverified" and not row.is_published
            for row in rows
        )
    assert client.get("/api/v1/destinations").json() == []


def test_admin_fails_closed_without_credentials(client):
    response = client.get("/admin")
    assert response.status_code == 503


def test_purchase_audit_api_is_admin_only(client):
    assert client.get("/api/v1/purchase-audits").status_code == 503


def test_admin_mutation_requires_csrf_origin_and_is_audited(client, app):
    app.state.settings.admin_username = "operator"
    app.state.settings.admin_password_hash = password_hasher.hash(
        "strong-test-password"
    )
    app.state.settings.admin_origin = "https://admin.test"
    auth = ("operator", "strong-test-password")
    page = client.get("/admin", auth=auth)
    assert page.status_code == 200
    csrf = re.search(r'name="csrf" value="([a-f0-9]+)"', page.text).group(1)
    form = {"csrf": csrf, "key": "map.enabled", "value": "{}", "is_enabled": "true"}
    assert client.post("/admin/configs", auth=auth, data=form).status_code == 403
    saved = client.post(
        "/admin/configs",
        auth=auth,
        headers={"Origin": "https://admin.test"},
        data=form,
        follow_redirects=False,
    )
    assert saved.status_code == 303
    with Session(app.state.engine) as db:
        assert (
            db.scalar(select(RemoteConfig).where(RemoteConfig.key == "map.enabled"))
            is not None
        )
        entry = db.scalar(select(AdminAudit))
        assert entry.actor == "operator"
        assert entry.resource_id != "None"
