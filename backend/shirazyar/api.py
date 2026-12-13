from datetime import datetime, timezone
from typing import Annotated

from fastapi import APIRouter, Depends, Header, HTTPException, Request, Response, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .db import get_db
from .limiting import limiter
from .models import (
    AnalyticsEvent,
    ContentVersion,
    Destination,
    Entitlement,
    FeatureFlag,
    ImageMetadata,
    PurchaseAudit,
    RemoteConfig,
    User,
)
from .myket import MyketVerifier
from .schemas import (
    AnalyticsAccepted,
    AnalyticsBatchIn,
    ContentVersionOut,
    DestinationOut,
    EntitlementOut,
    FeatureFlagOut,
    ImageOut,
    PurchaseAuditOut,
    PurchaseVerifyIn,
    PurchaseVerifyOut,
    RemoteConfigOut,
    SyncOut,
    SyncUpdate,
    UserRegistration,
    UserTokenOut,
)
from .security import (
    current_user,
    issue_user_token,
    keyed_hash,
    plain_hash,
    require_admin,
    require_secret,
)

router = APIRouter(prefix="/api/v1")


@router.get("/destinations", response_model=list[DestinationOut])
@limiter.limit("120/minute")
def destinations(
    request: Request, db: Session = Depends(get_db)
) -> list[DestinationOut]:
    rows = db.scalars(
        select(Destination)
        .where(
            Destination.is_published.is_(True),
            Destination.verification_status == "verified",
        )
        .order_by(Destination.name)
    ).all()
    result = []
    for row in rows:
        images = db.scalars(
            select(ImageMetadata).where(
                ImageMetadata.destination_id == row.id,
                ImageMetadata.is_verified.is_(True),
            )
        ).all()
        result.append(
            DestinationOut(
                id=row.id,
                slug=row.slug,
                name=row.name,
                latitude=row.latitude,
                longitude=row.longitude,
                categories=row.categories,
                images=[ImageOut.model_validate(image) for image in images],
                updated_at=row.updated_at,
            )
        )
    return result


@router.get("/content/version", response_model=ContentVersionOut)
def content_version(db: Session = Depends(get_db)) -> ContentVersion:
    row = db.scalar(select(ContentVersion).where(ContentVersion.is_current.is_(True)))
    if row is None:
        raise HTTPException(404, "no published content version")
    return row


@router.get("/remote-config", response_model=list[RemoteConfigOut])
def remote_config(db: Session = Depends(get_db)) -> list[RemoteConfig]:
    return list(
        db.scalars(
            select(RemoteConfig)
            .where(RemoteConfig.is_enabled.is_(True))
            .order_by(RemoteConfig.key)
        )
    )


@router.get("/feature-flags", response_model=list[FeatureFlagOut])
def feature_flags(db: Session = Depends(get_db)) -> list[FeatureFlag]:
    return list(db.scalars(select(FeatureFlag).order_by(FeatureFlag.key)))


@router.get("/images", response_model=list[ImageOut])
def images(db: Session = Depends(get_db)) -> list[ImageMetadata]:
    return list(
        db.scalars(select(ImageMetadata).where(ImageMetadata.is_verified.is_(True)))
    )


@router.get("/purchase-audits", response_model=list[PurchaseAuditOut])
@limiter.limit("30/minute")
def purchase_audits(
    request: Request,
    principal=Depends(require_admin),
    db: Session = Depends(get_db),
) -> list[PurchaseAudit]:
    return list(
        db.scalars(
            select(PurchaseAudit).order_by(PurchaseAudit.created_at.desc()).limit(200)
        )
    )


@router.post("/users/register", response_model=UserTokenOut, status_code=201)
@limiter.limit("10/hour")
def register_user(
    request: Request, payload: UserRegistration, db: Session = Depends(get_db)
) -> UserTokenOut:
    secret = require_secret(request.app.state.settings)
    installation_hash = keyed_hash(payload.installation_id, secret)
    if db.scalar(select(User.id).where(User.installation_hash == installation_hash)):
        raise HTTPException(409, "installation is already registered")
    token = issue_user_token()
    user = User(installation_hash=installation_hash, token_hash=plain_hash(token))
    db.add(user)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, "installation is already registered") from None
    return UserTokenOut(user_id=user.id, token=token)


@router.get("/users/me/sync", response_model=SyncOut)
def get_sync(user: User = Depends(current_user)) -> SyncOut:
    return SyncOut(version=user.sync_version, state=user.sync_state)


@router.put("/users/me/sync", response_model=SyncOut)
@limiter.limit("60/minute")
def update_sync(
    request: Request,
    payload: SyncUpdate,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
) -> SyncOut:
    result = (
        db.query(User)
        .filter(User.id == user.id, User.sync_version == payload.version)
        .update(
            {User.sync_state: payload.state, User.sync_version: User.sync_version + 1},
            synchronize_session=False,
        )
    )
    if result != 1:
        db.rollback()
        current = db.get(User, user.id)
        raise HTTPException(
            409,
            detail={
                "message": "sync version conflict",
                "current_version": current.sync_version,
            },
        )
    db.commit()
    return SyncOut(version=payload.version + 1, state=payload.state)


@router.get("/users/me/entitlements", response_model=list[EntitlementOut])
def entitlements(
    user: User = Depends(current_user), db: Session = Depends(get_db)
) -> list[Entitlement]:
    return list(db.scalars(select(Entitlement).where(Entitlement.user_id == user.id)))


@router.post("/purchases/myket/verify", response_model=PurchaseVerifyOut)
@limiter.limit("20/hour")
async def verify_purchase(
    request: Request,
    response: Response,
    payload: PurchaseVerifyIn,
    idempotency_key: Annotated[
        str, Header(alias="Idempotency-Key", min_length=8, max_length=128)
    ],
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
) -> PurchaseVerifyOut:
    secret = require_secret(request.app.state.settings)
    idempotency_hash = keyed_hash(idempotency_key, secret)
    purchase_token_hash = plain_hash(payload.purchase_token)
    fingerprint = plain_hash(
        f"{payload.product_id}:{payload.purchase_token}:{payload.signature}"
    )
    existing = db.scalar(
        select(PurchaseAudit).where(
            PurchaseAudit.user_id == user.id,
            PurchaseAudit.idempotency_hash == idempotency_hash,
        )
    )
    if existing:
        if existing.request_fingerprint != fingerprint:
            raise HTTPException(409, "idempotency key was used for a different request")
        if existing.status == "pending":
            response.status_code = status.HTTP_202_ACCEPTED
        elif existing.status == "error":
            response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
        return PurchaseVerifyOut(
            audit_id=existing.id,
            status=existing.status,
            verified=existing.status == "verified",
        )

    audit = PurchaseAudit(
        user_id=user.id,
        product_id=payload.product_id,
        idempotency_hash=idempotency_hash,
        purchase_token_hash=purchase_token_hash,
        request_fingerprint=fingerprint,
    )
    db.add(audit)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        existing = db.scalar(
            select(PurchaseAudit).where(
                PurchaseAudit.user_id == user.id,
                PurchaseAudit.idempotency_hash == idempotency_hash,
            )
        )
        if existing is None or existing.request_fingerprint != fingerprint:
            raise HTTPException(409, "idempotency conflict") from None
        if existing.status == "pending":
            response.status_code = status.HTTP_202_ACCEPTED
        elif existing.status == "error":
            response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
        return PurchaseVerifyOut(
            audit_id=existing.id,
            status=existing.status,
            verified=existing.status == "verified",
        )

    result = await MyketVerifier(request.app.state.settings).verify(
        payload.product_id,
        payload.purchase_token,
        payload.original_json,
        payload.signature,
    )
    audit = db.get(PurchaseAudit, audit.id)
    audit.provider_http_status = result.http_status
    audit.response_digest = result.response_digest
    audit.failure_code = result.failure_code
    audit.completed_at = datetime.now(timezone.utc)
    if result.verified:
        audit.status = "verified"
        audit.provider_reference_hash = plain_hash(result.provider_reference or "")
        entitlement = db.scalar(
            select(Entitlement).where(
                Entitlement.user_id == user.id,
                Entitlement.product_id == payload.product_id,
            )
        )
        if entitlement:
            entitlement.status = "active"
            entitlement.source = "myket"
            entitlement.purchase_audit_id = audit.id
        else:
            db.add(
                Entitlement(
                    user_id=user.id,
                    product_id=payload.product_id,
                    source="myket",
                    status="active",
                    purchase_audit_id=audit.id,
                )
            )
    else:
        denied_codes = {
            "purchase_not_verified",
            "product_not_allowed",
            "invalid_purchase_signature",
            "invalid_public_key",
            "package_mismatch",
            "product_mismatch",
            "token_mismatch",
            "purchase_not_completed",
        }
        audit.status = "denied" if result.failure_code in denied_codes else "error"
    db.commit()
    if audit.status == "error":
        response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
    return PurchaseVerifyOut(
        audit_id=audit.id, status=audit.status, verified=audit.status == "verified"
    )


@router.post("/analytics/events", response_model=AnalyticsAccepted, status_code=202)
@limiter.limit("120/minute")
def ingest_analytics(
    request: Request,
    payload: AnalyticsBatchIn,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
) -> AnalyticsAccepted:
    ids = [event.client_event_id for event in payload.events]
    existing = set(
        db.scalars(
            select(AnalyticsEvent.client_event_id).where(
                AnalyticsEvent.user_id == user.id,
                AnalyticsEvent.client_event_id.in_(ids),
            )
        )
    )
    accepted = 0
    seen = set(existing)
    for event in payload.events:
        if event.client_event_id in seen:
            continue
        seen.add(event.client_event_id)
        db.add(
            AnalyticsEvent(
                user_id=user.id,
                client_event_id=event.client_event_id,
                name=event.name,
                properties=event.properties,
                occurred_at=event.occurred_at,
            )
        )
        accepted += 1
    db.commit()
    return AnalyticsAccepted(
        accepted=accepted, duplicates=len(payload.events) - accepted
    )
