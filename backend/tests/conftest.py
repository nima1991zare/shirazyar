import pytest
from fastapi.testclient import TestClient

from shirazyar.config import Settings
from shirazyar.main import create_app
from shirazyar.models import Base


@pytest.fixture
def settings() -> Settings:
    return Settings(
        environment="test",
        database_url="sqlite+pysqlite:///:memory:",
        secret_key="test-secret-key-that-is-longer-than-32-characters",
        allowed_hosts=["testserver"],
        rate_limit_storage_uri="memory://",
    )


@pytest.fixture
def app(settings: Settings):
    return create_app(settings)


@pytest.fixture
def client(app):
    with TestClient(app) as test_client:
        Base.metadata.create_all(app.state.engine)
        yield test_client


@pytest.fixture
def registered(client: TestClient) -> tuple[dict, dict]:
    response = client.post(
        "/api/v1/users/register", json={"installation_id": "installation-00000001"}
    )
    assert response.status_code == 201
    body = response.json()
    return body, {"Authorization": f"Bearer {body['token']}"}
