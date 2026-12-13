import uuid
from datetime import datetime
from decimal import Decimal
from typing import Annotated, Any

from pydantic import (
    BaseModel,
    ConfigDict,
    Field,
    HttpUrl,
    StringConstraints,
    field_validator,
)

SafeKey = Annotated[
    str, StringConstraints(pattern=r"^[a-zA-Z0-9_.-]+$", min_length=1, max_length=100)
]


class DestinationOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    slug: str
    name: str
    latitude: Decimal
    longitude: Decimal
    categories: list[str]
    images: list["ImageOut"] = Field(default_factory=list)
    updated_at: datetime


class ImageOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    storage_key: str
    alt_text: str
    attribution: str
    mime_type: str | None
    width: int | None
    height: int | None


class ContentVersionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    version: int
    checksum: str
    published_at: datetime | None


class RemoteConfigOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    key: str
    value: dict[str, Any]
    min_app_version: str | None


class FeatureFlagOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    key: str
    is_enabled: bool
    rules: dict[str, Any]


class UserRegistration(BaseModel):
    installation_id: Annotated[str, StringConstraints(min_length=16, max_length=200)]


class UserTokenOut(BaseModel):
    user_id: uuid.UUID
    token: str
    token_type: str = "Bearer"


class SyncOut(BaseModel):
    version: int
    state: dict[str, Any]


class SyncUpdate(BaseModel):
    version: int = Field(ge=0)
    state: dict[str, Any]


class EntitlementOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    product_id: str
    source: str
    status: str
    expires_at: datetime | None


class PurchaseVerifyIn(BaseModel):
    product_id: Annotated[
        str,
        StringConstraints(pattern=r"^[a-zA-Z0-9._-]+$", min_length=1, max_length=160),
    ]
    purchase_token: Annotated[str, StringConstraints(min_length=8, max_length=4096)]
    original_json: Annotated[str, StringConstraints(min_length=20, max_length=16_384)]
    signature: Annotated[str, StringConstraints(min_length=20, max_length=8192)]


class PurchaseVerifyOut(BaseModel):
    audit_id: uuid.UUID
    status: str
    verified: bool


class PurchaseAuditOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    provider: str
    product_id: str
    status: str
    provider_http_status: int | None
    failure_code: str | None
    created_at: datetime
    completed_at: datetime | None


class AnalyticsEventIn(BaseModel):
    client_event_id: uuid.UUID
    name: SafeKey
    properties: dict[str, Any] = Field(default_factory=dict)
    occurred_at: datetime

    @field_validator("properties")
    @classmethod
    def bound_properties(cls, value: dict[str, Any]) -> dict[str, Any]:
        if len(value) > 30 or len(str(value)) > 8_000:
            raise ValueError("event properties are too large")
        return value


class AnalyticsBatchIn(BaseModel):
    events: list[AnalyticsEventIn] = Field(min_length=1, max_length=100)


class AnalyticsAccepted(BaseModel):
    accepted: int
    duplicates: int


class SeedDestination(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: Annotated[str, StringConstraints(min_length=1, max_length=200)]
    latitude: Decimal = Field(ge=-90, le=90)
    longitude: Decimal = Field(ge=-180, le=180)
    categories: list[SafeKey] = Field(min_length=1, max_length=20)
    source_urls: list[HttpUrl] = Field(min_length=1, max_length=10)
