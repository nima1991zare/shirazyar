import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shirazyar/data/local/app_database.dart';
import 'package:shirazyar/features/billing/data/billing_repository.dart';
import 'package:shirazyar/features/billing/domain/billing.dart';

class FakeBillingAdapter implements BillingAdapter {
  FakeBillingAdapter({this.restored});
  final BillingPurchase? restored;

  @override
  Future<BillingProduct?> loadProduct(String productId) async =>
      BillingProduct(id: productId, localizedPrice: 'قیمت Myket');

  @override
  Future<BillingPurchase?> purchase(String productId) async => restored;

  @override
  Future<BillingPurchase?> restore(String productId) async => restored;
}

Future<AppDatabase> _database() async {
  final database = AppDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  await database.customSelect('SELECT 1').get();
  return database;
}

BillingPurchase _purchase({
  String productId = 'shirazyar_pro_lifetime',
  String token = 'purchase-token',
  String originalJson = '{"purchaseState":0}',
  String signature = 'signature',
  bool locallyVerified = true,
}) => BillingPurchase(
  productId: productId,
  token: token,
  originalJson: originalJson,
  signature: signature,
  locallyVerified: locallyVerified,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('signature-verified purchase unlocks premium without a server', () async {
    final repository = BillingRepository(
      await _database(),
      adapter: FakeBillingAdapter(restored: _purchase()),
    );

    expect(await repository.restore(), isTrue);
    expect(await repository.isPremium(), isTrue);
  });

  test('unsigned purchase never unlocks premium', () async {
    final repository = BillingRepository(
      await _database(),
      adapter: FakeBillingAdapter(
        restored: _purchase(locallyVerified: false),
      ),
    );

    expect(await repository.restore(), isFalse);
    expect(await repository.isPremium(), isFalse);
  });

  test('receipt without a purchased state never unlocks premium', () async {
    final repository = BillingRepository(
      await _database(),
      adapter: FakeBillingAdapter(restored: _purchase(originalJson: '{}')),
    );

    expect(await repository.restore(), isFalse);
    expect(await repository.isPremium(), isFalse);
  });

  test('pending or refunded state never unlocks premium', () async {
    final repository = BillingRepository(
      await _database(),
      adapter: FakeBillingAdapter(
        restored: _purchase(originalJson: '{"purchaseState":1}'),
      ),
    );

    expect(await repository.restore(), isFalse);
    expect(await repository.isPremium(), isFalse);
  });

  test('another product never unlocks premium', () async {
    final repository = BillingRepository(
      await _database(),
      adapter: FakeBillingAdapter(
        restored: _purchase(productId: 'some_other_sku'),
      ),
    );

    expect(await repository.restore(), isFalse);
    expect(await repository.isPremium(), isFalse);
  });

  test('missing ownership does not unlock premium', () async {
    final repository = BillingRepository(
      await _database(),
      adapter: FakeBillingAdapter(),
    );

    expect(await repository.restore(), isFalse);
    expect(await repository.isPremium(), isFalse);
  });
}
