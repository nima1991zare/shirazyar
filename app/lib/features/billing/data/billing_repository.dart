import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/app_config.dart';
import '../../../core/security/secure_token_storage.dart';
import '../../../data/local/app_database.dart';
import '../domain/billing.dart';
import 'myket_billing_adapter.dart';

class BillingRepository {
  BillingRepository(
    this._database, {
    BillingAdapter? adapter,
    Dio? dio,
    SecureTokenStorage? storage,
  }) : _adapter = adapter ?? const MyketBillingAdapter(),
       _dio = dio ?? Dio(),
       _storage = storage ?? const SecureTokenStorage();

  final AppDatabase _database;
  final BillingAdapter _adapter;
  final Dio _dio;
  final SecureTokenStorage _storage;

  Future<BillingProduct?> product() =>
      _adapter.loadProduct(AppConfig.premiumProductId);

  Future<bool> isPremium() async =>
      await _database.setting('premium_verified') == 'true';

  Future<bool> purchase() async {
    final purchase = await _adapter.purchase(AppConfig.premiumProductId);
    return purchase != null && await _verify(purchase);
  }

  Future<bool> restore() async {
    final purchase = await _adapter.restore(AppConfig.premiumProductId);
    return purchase != null && await _verify(purchase);
  }

  /// Server verification is authoritative whenever a backend is configured.
  /// Without one, the RSA signature Myket put on the receipt — checked natively
  /// against the app's public key — is the only proof available, so it is what
  /// we require. Neither path ever trusts an unsigned or unparsable receipt.
  Future<bool> _verify(BillingPurchase purchase) async {
    if (purchase.productId != AppConfig.premiumProductId) return false;
    return AppConfig.apiBaseUrl.isEmpty
        ? _verifyLocally(purchase)
        : _verifyWithServer(purchase);
  }

  Future<bool> _verifyLocally(BillingPurchase purchase) async {
    if (!purchase.locallyVerified ||
        purchase.token.isEmpty ||
        purchase.signature.isEmpty ||
        purchase.purchaseState != 0) {
      return false;
    }
    await _database.setSetting('premium_verified', 'true');
    return true;
  }

  Future<bool> _verifyWithServer(BillingPurchase purchase) async {
    try {
      final token = await _userToken();
      final response = await _dio.post<Map<String, dynamic>>(
        '${AppConfig.apiBaseUrl}/api/v1/purchases/myket/verify',
        data: {
          'product_id': purchase.productId,
          'purchase_token': purchase.token,
          'original_json': purchase.originalJson,
          'signature': purchase.signature,
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Idempotency-Key': const Uuid().v4(),
          },
        ),
      );
      if (response.data?['verified'] == true) {
        await _database.setSetting('premium_verified', 'true');
        return true;
      }
    } on DioException {
      return false;
    }
    return false;
  }

  Future<String> _userToken() async {
    final stored = await _storage.read(key: 'backend_user_token');
    if (stored != null) return stored;
    var installationId = await _storage.read(key: 'installation_id');
    installationId ??= '${const Uuid().v4()}-${const Uuid().v4()}';
    await _storage.write(key: 'installation_id', value: installationId);
    final response = await _dio.post<Map<String, dynamic>>(
      '${AppConfig.apiBaseUrl}/api/v1/users/register',
      data: {'installation_id': installationId},
    );
    final token = response.data?['token'] as String?;
    if (token == null || token.isEmpty) {
      throw StateError('Backend registration failed');
    }
    await _storage.write(key: 'backend_user_token', value: token);
    return token;
  }
}
