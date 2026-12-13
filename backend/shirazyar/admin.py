import json
import re
import uuid
from datetime import datetime, timezone
from decimal import Decimal
from pathlib import Path
from typing import Annotated

from fastapi import APIRouter, Depends, Form, HTTPException, Request
from fastapi.responses import RedirectResponse
from fastapi.templating import Jinja2Templates
from sqlalchemy import select, update
from sqlalchemy.orm import Session

from .db import get_db
from .limiting import limiter
from .models import (
    AdminAudit,
    ContentVersion,
    Destination,
    FeatureFlag,
    ImageMetadata,
    PurchaseAudit,
    RemoteConfig,
)
from .security import AdminPrincipal, csrf_token, require_admin, verify_admin_mutation

router = APIRouter(prefix="/admin", include_in_schema=False)
templates = Jinja2Templates(directory=Path(__file__).with_name("templates"))
SLUG = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")


def audit(
    db: Session,
    principal: AdminPrincipal,
    action: str,
    resource: object,
    resource_id: object,
) -> None:
    if resource_id is None:
        db.flush()
        resource_id = resource.id
    db.add(
        AdminAudit(
            actor=principal.username,
            action=action,
            resource_type=resource.__class__.__name__,
            resource_id=str(resource_id),
        )
    )


def json_object(value: str, field: str) -> dict:
    try:
        parsed = json.loads(value)
    except json.JSONDecodeError as exc:
        raise HTTPException(422, f"{field} must be valid JSON") from exc
    if not isinstance(parsed, dict):
        raise HTTPException(422, f"{field} must be a JSON object")
    return parsed


def mutation(request: Request, csrf: str, principal: AdminPrincipal) -> None:
    verify_admin_mutation(request, csrf, principal)


def optional_uuid(value: str, field: str) -> uuid.UUID | None:
    if not value:
        return None
    try:
        return uuid.UUID(value)
    except ValueError as exc:
        raise HTTPException(422, f"{field} must be a UUID") from exc


@router.get("")
@limiter.limit("10/minute")
def dashboard(
    request: Request,
    principal: AdminPrincipal = Depends(require_admin),
    db: Session = Depends(get_db),
):
    token = csrf_token(request.app.state.settings, principal.username)
    response = templates.TemplateResponse(
        request,
        "admin.html",
        {
            "csrf": token,
            "destinations": db.scalars(
                select(Destination).order_by(Destination.name)
            ).all(),
            "versions": db.scalars(
                select(ContentVersion).order_by(ContentVersion.version.desc())
            ).all(),
            "configs": db.scalars(
                select(RemoteConfig).order_by(RemoteConfig.key)
            ).all(),
            "flags": db.scalars(select(FeatureFlag).order_by(FeatureFlag.key)).all(),
            "images": db.scalars(
                select(ImageMetadata).order_by(ImageMetadata.storage_key)
            ).all(),
            "purchases": db.scalars(
                select(PurchaseAudit)
                .order_by(PurchaseAudit.created_at.desc())
                .limit(100)
            ).all(),
        },
    )
    response.set_cookie(
        "admin_csrf",
        token,
        secure=request.app.state.settings.environment == "production",
        httponly=True,
        samesite="strict",
        max_age=3600,
    )
    response.headers["Cache-Control"] = "no-store"
    response.headers["Content-Security-Policy"] = (
        "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'"
    )
    return response


@router.post("/destinations")
def save_destination(
    request: Request,
    csrf: Annotated[str, Form()],
    row_id: Annotated[str, Form()] = "",
    slug: Annotated[str, Form(max_length=160)] = "",
    name: Annotated[str, Form(max_length=200)] = "",
    latitude: Annotated[Decimal, Form(ge=-90, le=90)] = Decimal(0),
    longitude: Annotated[Decimal, Form(ge=-180, le=180)] = Decimal(0),
    categories: Annotated[str, Form()] = "",
    source_urls: Annotated[str, Form()] = "",
    verification_status: Annotated[str, Form()] = "unverified",
    is_published: Annotated[bool, Form()] = False,
    principal: AdminPrincipal = Depends(require_admin),
    db: Session = Depends(get_db),
):
    mutation(request, csrf, principal)
    if not SLUG.fullmatch(slug) or not name.strip():
        raise HTTPException(422, "invalid destination slug or name")
    if verification_status not in {"unverified", "verified", "rejected"}:
        raise HTTPException(422, "invalid verification status")
    urls = [item.strip() for item in source_urls.splitlines() if item.strip()]
    if any(not url.startswith("https://") for url in urls):
        raise HTTPException(422, "source URLs must use HTTPS")
    values = {
        "slug": slug,
        "name": name.strip(),
        "latitude": latitude,
        "longitude": longitude,
        "categories": [item.strip() for item in categories.split(",") if item.strip()],
        "source_urls": urls,
        "verification_status": verification_status,
        "is_published": is_published,
    }
    parsed_id = optional_uuid(row_id, "row_id")
    row = db.get(Destination, parsed_id) if parsed_id else Destination(**values)
    if row_id and row is None:
        raise HTTPException(404, "destination not found")
    if row_id:
        for key, value in values.items():
            setattr(row, key, value)
    else:
        db.add(row)
    audit(db, principal, "update" if row_id else "create", row, row.id)
    db.commit()
    return RedirectResponse("/admin", 303)


@router.post("/destinations/{row_id}/delete")
def delete_destination(
    row_id: uuid.UUID,
    request: Request,
    csrf: Annotated[str, Form()],
    principal: AdminPrincipal = Depends(require_admin),
    db: Session = Depends(get_db),
):
    mutation(request, csrf, principal)
    row = db.get(Destination, row_id)
    if row is None:
        raise HTTPException(404, "destination not found")
    audit(db, principal, "delete", row, row.id)
    db.delete(row)
    db.commit()
    return RedirectResponse("/admin", 303)


@router.post("/versions")
def save_version(
    request: Request,
    csrf: Annotated[str, Form()],
    version: Annotated[int, Form(ge=1)],
    checksum: Annotated[str, Form(pattern=r"^[a-fA-F0-9]{64}$")],
    notes: Annotated[str, Form(max_length=2000)] = "",
    is_current: Annotated[bool, Form()] = False,
    principal: AdminPrincipal = Depends(require_admin),
    db: Session = Depends(get_db),
):
    mutation(request, csrf, principal)
    row = db.scalar(select(ContentVersion).where(ContentVersion.version == version))
    if is_current:
        db.execute(update(ContentVersion).values(is_current=False))
    if row:
        row.checksum, row.notes, row.is_current = checksum.lower(), notes, is_current
        action = "update"
    else:
        row = ContentVersion(
            version=version,
            checksum=checksum.lower(),
            notes=notes,
            is_current=is_current,
        )
        db.add(row)
        action = "create"
    if is_current:
        row.published_at = datetime.now(timezone.utc)
    audit(db, principal, action, row, row.id)
    db.commit()
    return RedirectResponse("/admin", 303)


@router.post("/versions/{row_id}/delete")
def delete_version(
    row_id: uuid.UUID,
    request: Request,
    csrf: Annotated[str, Form()],
    principal: AdminPrincipal = Depends(require_admin),
    db: Session = Depends(get_db),
):
    mutation(request, csrf, principal)
    row = db.get(ContentVersion, row_id)
    if row is None:
        raise HTTPException(404, "content version not found")
    audit(db, principal, "delete", row, row.id)
    db.delete(row)
    db.commit()
    return RedirectResponse("/admin", 303)


@router.post("/configs")
def save_config(
    request: Request,
    csrf: Annotated[str, Form()],
    key: Annotated[str, Form(pattern=r"^[a-zA-Z0-9_.-]{1,100}$")],
    value: Annotated[str, Form()],
    min_app_version: Annotated[str, Form(max_length=30)] = "",
    is_enabled: Annotated[bool, Form()] = False,
    principal: AdminPrincipal = Depends(require_admin),
    db: Session = Depends(get_db),
):
    mutation(request, csrf, principal)
    row = db.scalar(select(RemoteConfig).where(RemoteConfig.key == key))
    parsed = json_object(value, "value")
    if row:
        row.value, row.min_app_version, row.is_enabled = (
            parsed,
            min_app_version or None,
            is_enabled,
        )
        action = "update"
    else:
        row = RemoteConfig(
            key=key,
            value=parsed,
            min_app_version=min_app_version or None,
            is_enabled=is_enabled,
        )
        db.add(row)
        action = "create"
    audit(db, principal, action, row, row.id)
    db.commit()
    return RedirectResponse("/admin", 303)


@router.post("/configs/{row_id}/delete")
def delete_config(
    row_id: uuid.UUID,
    request: Request,
    csrf: Annotated[str, Form()],
    principal: AdminPrincipal = Depends(require_admin),
    db: Session = Depends(get_db),
):
    return delete_managed(
        row_id, request, csrf, principal, db, RemoteConfig, "remote config"
    )


@router.post("/flags")
def save_flag(
    request: Request,
    csrf: Annotated[str, Form()],
    key: Annotated[str, Form(pattern=r"^[a-zA-Z0-9_.-]{1,100}$")],
    rules: Annotated[str, Form()],
    description: Annotated[str, Form(max_length=500)] = "",
    is_enabled: Annotated[bool, Form()] = False,
    principal: AdminPrincipal = Depends(require_admin),
    db: Session = Depends(get_db),
):
    mutation(request, csrf, principal)
    row = db.scalar(select(FeatureFlag).where(FeatureFlag.key == key))
    parsed = json_object(rules, "rules")
    if row:
        row.rules, row.description, row.is_enabled = parsed, description, is_enabled
        action = "update"
    else:
        row = FeatureFlag(
            key=key, rules=parsed, description=description, is_enabled=is_enabled
        )
        db.add(row)
        action = "create"
    audit(db, principal, action, row, row.id)
    db.commit()
    return RedirectResponse("/admin", 303)


@router.post("/flags/{row_id}/delete")
def delete_flag(
    row_id: uuid.UUID,
    request: Request,
    csrf: Annotated[str, Form()],
    principal: AdminPrincipal = Depends(require_admin),
    db: Session = Depends(get_db),
):
    return delete_managed(
        row_id, request, csrf, principal, db, FeatureFlag, "feature flag"
    )


@router.post("/images")
def save_image(
    request: Request,
    csrf: Annotated[str, Form()],
    storage_key: Annotated[str, Form(min_length=1, max_length=500)],
    row_id: Annotated[str, Form()] = "",
    destination_id: Annotated[str, Form()] = "",
    source_url: Annotated[str, Form(max_length=1000)] = "",
    alt_text: Annotated[str, Form(max_length=300)] = "",
    attribution: Annotated[str, Form(max_length=500)] = "",
    mime_type: Annotated[str, Form(max_length=100)] = "",
    width: Annotated[int | None, Form(gt=0)] = None,
    height: Annotated[int | None, Form(gt=0)] = None,
    sha256: Annotated[str, Form(pattern=r"^$|^[a-fA-F0-9]{64}$")] = "",
    is_verified: Annotated[bool, Form()] = False,
    principal: AdminPrincipal = Depends(require_admin),
    db: Session = Depends(get_db),
):
    mutation(request, csrf, principal)
    if source_url and not source_url.startswith("https://"):
        raise HTTPException(422, "source URL must use HTTPS")
    values = {
        "destination_id": optional_uuid(destination_id, "destination_id"),
        "storage_key": storage_key,
        "source_url": source_url or None,
        "alt_text": alt_text,
        "attribution": attribution,
        "mime_type": mime_type or None,
        "width": width,
        "height": height,
        "sha256": sha256.lower() or None,
        "is_verified": is_verified,
    }
    parsed_id = optional_uuid(row_id, "row_id")
    row = db.get(ImageMetadata, parsed_id) if parsed_id else ImageMetadata(**values)
    if row_id and row is None:
        raise HTTPException(404, "image not found")
    if row_id:
        for key, value in values.items():
            setattr(row, key, value)
    else:
        db.add(row)
    audit(db, principal, "update" if row_id else "create", row, row.id)
    db.commit()
    return RedirectResponse("/admin", 303)


@router.post("/images/{row_id}/delete")
def delete_image(
    row_id: uuid.UUID,
    request: Request,
    csrf: Annotated[str, Form()],
    principal: AdminPrincipal = Depends(require_admin),
    db: Session = Depends(get_db),
):
    return delete_managed(row_id, request, csrf, principal, db, ImageMetadata, "image")


def delete_managed(row_id, request, csrf, principal, db, model, label):
    mutation(request, csrf, principal)
    row = db.get(model, row_id)
    if row is None:
        raise HTTPException(404, f"{label} not found")
    audit(db, principal, "delete", row, row.id)
    db.delete(row)
    db.commit()
    return RedirectResponse("/admin", 303)
