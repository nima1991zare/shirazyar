import asyncio
import base64
import json

import httpx
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa

from shirazyar.config import Settings
from shirazyar.myket import MyketVerifier


def test_myket_signature_and_current_server_endpoint(monkeypatch):
    private_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    public_der = private_key.public_key().public_bytes(
        serialization.Encoding.DER,
        serialization.PublicFormat.SubjectPublicKeyInfo,
    )
    original = json.dumps(
        {
            "packageName": "ir.nimazare.shirazyar",
            "productId": "shirazyar_pro_lifetime",
            "purchaseState": 0,
            "token": "verified-purchase-token",
        },
        separators=(",", ":"),
    )
    signature = private_key.sign(
        original.encode(), padding.PKCS1v15(), hashes.SHA1()
    )
    captured = {}

    class FakeClient:
        def __init__(self, **kwargs):
            captured["timeout"] = kwargs["timeout"]

        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return None

        async def post(self, url, *, headers, json):
            captured.update(url=url, headers=headers, json=json)
            return httpx.Response(
                200,
                json={"purchaseState": 0, "orderId": "order-reference"},
            )

    monkeypatch.setattr(httpx, "AsyncClient", FakeClient)
    settings = Settings(
        environment="test",
        myket_access_token="server-secret",
        myket_package_name="ir.nimazare.shirazyar",
        myket_public_key=base64.b64encode(public_der).decode(),
    )
    result = asyncio.run(
        MyketVerifier(settings).verify(
            "shirazyar_pro_lifetime",
            "verified-purchase-token",
            original,
            base64.b64encode(signature).decode(),
        )
    )

    assert result.verified is True
    assert captured["url"].endswith(
        "/api/partners/applications/ir.nimazare.shirazyar/"
        "purchases/products/shirazyar_pro_lifetime/verify"
    )
    assert captured["headers"]["X-Access-Token"] == "server-secret"
    assert captured["json"] == {"tokenId": "verified-purchase-token"}


def test_myket_rejects_invalid_signature_without_network(monkeypatch):
    settings = Settings(
        environment="test",
        myket_access_token="server-secret",
        myket_package_name="ir.nimazare.shirazyar",
        myket_public_key=base64.b64encode(b"not-a-der-key").decode(),
    )
    result = asyncio.run(
        MyketVerifier(settings).verify(
            "shirazyar_pro_lifetime", "purchase-token", "{}", "invalid-signature"
        )
    )
    assert result.verified is False
    assert result.failure_code in {"invalid_purchase_signature", "invalid_public_key"}
