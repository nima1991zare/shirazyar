import 'dart:convert';

enum BillingAvailability { loading, ready, unavailable }

class BillingProduct {
  const BillingProduct({required this.id, required this.localizedPrice});
  final String id;
  final String localizedPrice;
}

class BillingPurchase {
  const BillingPurchase({
    required this.productId,
    required this.token,
    required this.originalJson,
    required this.signature,
    this.locallyVerified = false,
  });
  final String productId;
  final String token;
  final String originalJson;
  final String signature;

  /// True only when the platform checked the payload's RSA signature against
  /// the Myket public key compiled into the app. Defaults to false so any
  /// payload that skips that check can never unlock Premium.
  final bool locallyVerified;

  /// Myket's `purchaseState` from the original receipt; 0 means purchased.
  /// Returns null when the receipt is absent or unparsable.
  int? get purchaseState {
    try {
      final decoded = jsonDecode(originalJson);
      if (decoded is! Map<String, dynamic>) return null;
      final state = decoded['purchaseState'];
      if (state is int) return state;
      if (state is String) return int.tryParse(state);
      return null;
    } on FormatException {
      return null;
    }
  }

  factory BillingPurchase.fromMap(Map<Object?, Object?> value) =>
      BillingPurchase(
        productId: value['productId'] as String,
        token: value['token'] as String,
        originalJson: value['originalJson'] as String,
        signature: value['signature'] as String,
        locallyVerified: value['verified'] == true,
      );
}

abstract interface class BillingAdapter {
  Future<BillingProduct?> loadProduct(String productId);
  Future<BillingPurchase?> purchase(String productId);
  Future<BillingPurchase?> restore(String productId);
}
