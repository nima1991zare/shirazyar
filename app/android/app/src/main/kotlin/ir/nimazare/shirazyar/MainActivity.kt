package ir.nimazare.shirazyar

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.embedding.android.FlutterActivity
import ir.myket.billingclient.IabHelper
import ir.myket.billingclient.util.Inventory
import ir.myket.billingclient.util.Purchase
import java.security.KeyFactory
import java.security.KeyStore
import java.security.Signature
import java.security.spec.X509EncodedKeySpec
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    private val channelName = "ir.nimazare.shirazyar/myket_billing"
    private val secureChannelName = "ir.nimazare.shirazyar/secure_storage"
    private val keyAlias = "shirazyar_secure_tokens_v1"
    private var helper: IabHelper? = null
    private var setupComplete = false
    private var setupInProgress = false
    private val setupCallbacks = mutableListOf<(Boolean, String?) -> Unit>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                val productId = call.argument<String>("productId")
                if (productId.isNullOrBlank()) {
                    result.error("invalid_product", "Product ID is required", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "loadProduct" -> loadProduct(productId, result)
                    "purchase" -> purchase(productId, result)
                    "restore" -> restore(productId, result)
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, secureChannelName)
            .setMethodCallHandler { call, result ->
                val key = call.argument<String>("key")
                if (key.isNullOrBlank()) {
                    result.error("invalid_key", "Storage key is required", null)
                    return@setMethodCallHandler
                }
                try {
                    when (call.method) {
                        "read" -> result.success(readSecureValue(key))
                        "write" -> {
                            val value = call.argument<String>("value")
                            if (value == null) {
                                result.error("invalid_value", "Storage value is required", null)
                            } else {
                                writeSecureValue(key, value)
                                result.success(null)
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("secure_storage_error", "Secure storage operation failed", null)
                }
            }
    }

    private fun ensureSetup(callback: (Boolean, String?) -> Unit) {
        if (BuildConfig.MYKET_PUBLIC_KEY.isBlank()) {
            callback(false, "Myket public key is not configured")
            return
        }
        if (setupComplete) {
            callback(true, null)
            return
        }
        setupCallbacks.add(callback)
        if (setupInProgress) return
        setupInProgress = true
        helper = IabHelper(this, BuildConfig.MYKET_PUBLIC_KEY).also { billing ->
            billing.enableDebugLogging(false)
            billing.startSetup { setupResult ->
                setupInProgress = false
                setupComplete = setupResult.isSuccess
                val callbacks = setupCallbacks.toList()
                setupCallbacks.clear()
                callbacks.forEach { it(setupComplete, setupResult.message) }
            }
        }
    }

    private fun loadProduct(productId: String, result: MethodChannel.Result) {
        ensureSetup { ready, message ->
            if (!ready) {
                result.error("billing_unavailable", message, null)
                return@ensureSetup
            }
            helper?.queryInventoryAsync(true, listOf(productId)) { queryResult, inventory ->
                if (queryResult.isFailure || inventory == null) {
                    result.error("query_failed", queryResult.message, null)
                    return@queryInventoryAsync
                }
                val details = inventory.getSkuDetails(productId)
                if (details == null || details.price.isNullOrBlank()) {
                    result.error("product_unavailable", "Product details were not returned by Myket", null)
                } else {
                    result.success(mapOf("productId" to productId, "price" to details.price))
                }
            }
        }
    }

    private fun purchase(productId: String, result: MethodChannel.Result) {
        ensureSetup { ready, message ->
            if (!ready) {
                result.error("billing_unavailable", message, null)
                return@ensureSetup
            }
            helper?.launchPurchaseFlow(this, productId, { purchaseResult, purchase ->
                if (purchaseResult.isFailure || purchase == null) {
                    val code = if (purchaseResult.response == IabHelper.BILLING_RESPONSE_RESULT_USER_CANCELED ||
                        purchaseResult.response == IabHelper.IABHELPER_USER_CANCELLED) "cancelled" else "purchase_failed"
                    result.error(code, purchaseResult.message, null)
                } else {
                    result.success(purchaseMap(purchase))
                }
            }, "")
        }
    }

    private fun restore(productId: String, result: MethodChannel.Result) {
        ensureSetup { ready, message ->
            if (!ready) {
                result.error("billing_unavailable", message, null)
                return@ensureSetup
            }
            helper?.queryInventoryAsync(true, listOf(productId)) { queryResult, inventory: Inventory? ->
                if (queryResult.isFailure || inventory == null) {
                    result.error("restore_failed", queryResult.message, null)
                    return@queryInventoryAsync
                }
                val purchase = inventory.getPurchase(productId)
                if (purchase == null) result.success(null) else result.success(purchaseMap(purchase))
            }
        }
    }

    private fun purchaseMap(purchase: Purchase): Map<String, Any> = mapOf(
        "productId" to purchase.sku,
        "token" to purchase.token,
        "originalJson" to purchase.originalJson,
        "signature" to purchase.signature,
        // IabHelper already rejects payloads whose signature does not match the
        // configured public key. Re-checking here makes the result explicit so
        // Dart can grant the entitlement offline without trusting the channel.
        "verified" to verifySignature(purchase.originalJson, purchase.signature),
    )

    private fun verifySignature(originalJson: String?, signature: String?): Boolean {
        val encodedKey = BuildConfig.MYKET_PUBLIC_KEY
        if (encodedKey.isBlank() || originalJson.isNullOrBlank() || signature.isNullOrBlank()) {
            return false
        }
        return try {
            val publicKey = KeyFactory.getInstance("RSA").generatePublic(
                X509EncodedKeySpec(Base64.decode(encodedKey, Base64.DEFAULT)),
            )
            Signature.getInstance("SHA1withRSA").run {
                initVerify(publicKey)
                update(originalJson.toByteArray(Charsets.UTF_8))
                verify(Base64.decode(signature, Base64.DEFAULT))
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun secretKey(): SecretKey {
        val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (keyStore.getKey(keyAlias, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(
            KeyGenParameterSpec.Builder(
                keyAlias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .build(),
        )
        return generator.generateKey()
    }

    private fun writeSecureValue(key: String, value: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, secretKey())
        val encrypted = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        val packed = Base64.encodeToString(cipher.iv + encrypted, Base64.NO_WRAP)
        getSharedPreferences("secure_tokens", MODE_PRIVATE).edit().putString(key, packed).apply()
    }

    private fun readSecureValue(key: String): String? {
        val packed = getSharedPreferences("secure_tokens", MODE_PRIVATE).getString(key, null) ?: return null
        val bytes = Base64.decode(packed, Base64.NO_WRAP)
        if (bytes.size <= 12) return null
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, secretKey(), GCMParameterSpec(128, bytes.copyOfRange(0, 12)))
        return String(cipher.doFinal(bytes.copyOfRange(12, bytes.size)), Charsets.UTF_8)
    }

    override fun onDestroy() {
        helper?.dispose()
        helper = null
        super.onDestroy()
    }
}
