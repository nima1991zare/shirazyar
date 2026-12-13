import base64
import hashlib
import json
from dataclasses import dataclass
from urllib.parse import quote

import httpx
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa

from .config import Settings


@dataclass(frozen=True)
class VerificationResult:
    verified: bool
    failure_code: str | None
    http_status: int | None = None
    provider_reference: str | None = None
    response_digest: str | None = None


class MyketVerifier:
    def __init__(self, settings: Settings) -> None:
        self.settings = settings

    def _verify_local_signature(
        self,
        product_id: str,
        purchase_token: str,
        original_json: str,
        signature: str,
    ) -> str | None:
        try:
            key_bytes = base64.b64decode(self.settings.myket_public_key, validate=True)
            public_key = serialization.load_der_public_key(key_bytes)
            if not isinstance(public_key, rsa.RSAPublicKey):
                return "invalid_public_key"
            public_key.verify(
                base64.b64decode(signature, validate=True),
                original_json.encode("utf-8"),
                padding.PKCS1v15(),
                hashes.SHA1(),  # Myket Billing 1.19 legacy signature algorithm.
            )
            purchase = json.loads(original_json)
        except (ValueError, TypeError, json.JSONDecodeError, InvalidSignature):
            return "invalid_purchase_signature"

        token = purchase.get("token") or purchase.get("purchaseToken")
        if purchase.get("packageName") != self.settings.myket_package_name:
            return "package_mismatch"
        if purchase.get("productId") != product_id:
            return "product_mismatch"
        if token != purchase_token:
            return "token_mismatch"
        if purchase.get("purchaseState") != 0:
            return "purchase_not_completed"
        return None

    async def verify(
        self,
        product_id: str,
        purchase_token: str,
        original_json: str,
        signature: str,
    ) -> VerificationResult:
        if product_id not in self.settings.myket_allowed_products:
            return VerificationResult(False, "product_not_allowed")
        if not all(
            (
                self.settings.myket_access_token,
                self.settings.myket_package_name,
                self.settings.myket_public_key,
            )
        ):
            return VerificationResult(False, "provider_not_configured")
        if not self.settings.myket_api_base_url.startswith("https://"):
            return VerificationResult(False, "provider_endpoint_not_https")

        local_failure = self._verify_local_signature(
            product_id, purchase_token, original_json, signature
        )
        if local_failure:
            return VerificationResult(False, local_failure)

        package = quote(self.settings.myket_package_name, safe="")
        sku = quote(product_id, safe="")
        url = (
            f"{self.settings.myket_api_base_url.rstrip('/')}"
            f"/api/partners/applications/{package}/purchases/products/{sku}/verify"
        )
        try:
            async with httpx.AsyncClient(
                timeout=httpx.Timeout(10.0, connect=3.0)
            ) as client:
                response = await client.post(
                    url,
                    headers={
                        "X-Access-Token": self.settings.myket_access_token,
                        "Accept": "application/json",
                    },
                    json={"tokenId": purchase_token},
                )
        except httpx.HTTPError:
            return VerificationResult(False, "provider_unreachable")

        digest = hashlib.sha256(response.content).hexdigest()
        if response.status_code != 200:
            return VerificationResult(
                False,
                "provider_rejected_request",
                response.status_code,
                response_digest=digest,
            )
        try:
            payload = response.json()
        except ValueError:
            return VerificationResult(
                False,
                "provider_invalid_response",
                response.status_code,
                response_digest=digest,
            )

        if not isinstance(payload, dict) or payload.get("purchaseState") != 0:
            return VerificationResult(
                False,
                "purchase_not_verified",
                response.status_code,
                response_digest=digest,
            )
        reference = payload.get("orderId") or purchase_token
        if not isinstance(reference, str) or not reference:
            return VerificationResult(
                False,
                "provider_invalid_response",
                response.status_code,
                response_digest=digest,
            )
        return VerificationResult(True, None, response.status_code, reference, digest)
