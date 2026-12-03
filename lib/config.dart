/// ======================================================================
///  APP SETTINGS – change these 3 lines for each restaurant you sell to
/// ======================================================================
class AppConfig {
  /// Your website address (no slash at the end)
  static const String baseUrl = 'https://civil-darkseagreen-squirrel-14.hostingersite.com';

  /// Restaurant slug from Super Admin. Leave empty when the website above
  /// opens this restaurant directly (custom domain or default restaurant).
  static const String restaurantSlug = '';

  /// Shown on the splash screen before the restaurant details load
  static const String appName = 'Restaurant';

  /// Used by OpenStreetMap to identify the app (keep it unique)
  static const String packageId = 'com.restro.restro_app';
}
