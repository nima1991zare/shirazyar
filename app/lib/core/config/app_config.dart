abstract final class AppConfig {
  static const productName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'ShirazYar',
  );
  static const packageName = String.fromEnvironment(
    'PACKAGE_NAME',
    defaultValue: 'ir.nimazare.shirazyar',
  );
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );
  static const mapProvider = String.fromEnvironment(
    'MAP_PROVIDER',
    defaultValue: 'none',
  );
  static const premiumProductId = String.fromEnvironment(
    'PREMIUM_PRODUCT_ID',
    defaultValue: 'shirazyar_pro_lifetime',
  );
  static const supportEmail = 'Nima1991zare@gmail.com';
}
