import 'package:flutter/services.dart';

import '../domain/billing.dart';

class MyketBillingAdapter implements BillingAdapter {
  const MyketBillingAdapter();

  static const _channel = MethodChannel('ir.nimazare.shirazyar/myket_billing');

  @override
  Future<BillingProduct?> loadProduct(String productId) async {
    final result = await _channel.invokeMapMethod<Object?, Object?>(
      'loadProduct',
      {'productId': productId},
    );
    if (result == null || result['price'] == null) return null;
    return BillingProduct(
      id: productId,
      localizedPrice: result['price']! as String,
    );
  }

  @override
  Future<BillingPurchase?> purchase(String productId) async {
    final result = await _channel.invokeMapMethod<Object?, Object?>(
      'purchase',
      {'productId': productId},
    );
    return result == null ? null : BillingPurchase.fromMap(result);
  }

  @override
  Future<BillingPurchase?> restore(String productId) async {
    final result = await _channel.invokeMapMethod<Object?, Object?>('restore', {
      'productId': productId,
    });
    return result == null ? null : BillingPurchase.fromMap(result);
  }
}
