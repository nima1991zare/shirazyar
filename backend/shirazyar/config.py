from functools import lru_cache
from typing import Literal

from pydantic import Field, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env", env_file_encoding="utf-8", extra="ignore"
    )

    environment: Literal["development", "test", "production"] = "development"
    database_url: str = "postgresql+psycopg://localhost/shirazyar"
    secret_key: str = ""
    allowed_hosts: list[str] = Field(
        default_factory=lambda: ["localhost", "testserver"]
    )
    cors_origins: list[str] = Field(default_factory=list)
    rate_limit_storage_uri: str = "memory://"
    admin_username: str = ""
    admin_password_hash: str = ""
    admin_origin: str = ""
    myket_api_base_url: str = "https://developer.myket.ir"
    myket_access_token: str = ""
    myket_package_name: str = ""
    myket_public_key: str = ""
    myket_allowed_products: list[str] = Field(
        default_factory=lambda: ["shirazyar_pro_lifetime"]
    )
    log_level: str = "INFO"
    max_request_bytes: int = 262_144

    @model_validator(mode="after")
    def validate_production(self) -> "Settings":
        if self.environment == "production":
            if len(self.secret_key) < 32:
                raise ValueError(
                    "SECRET_KEY must contain at least 32 characters in production"
                )
            if not self.allowed_hosts or "*" in self.allowed_hosts:
                raise ValueError("ALLOWED_HOSTS must be explicit in production")
            if self.rate_limit_storage_uri == "memory://":
                raise ValueError(
                    "A shared RATE_LIMIT_STORAGE_URI is required in production"
                )
        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()
