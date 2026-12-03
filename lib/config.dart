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

  /// ---------------- Push notifications (Firebase) ----------------
  /// Firebase console → Project settings → General → "Your apps" → Android app
  /// (or open google-services.json). Leave empty to run the app without push.
  static const String firebaseApiKey = '';      // "current_key"        e.g. AIzaSy...
  static const String firebaseAppId = '';       // "mobilesdk_app_id"   e.g. 1:1234567890:android:abc123
  static const String firebaseSenderId = '';    // "project_number"     e.g. 1234567890
  static const String firebaseProjectId = '';   // "project_id"         e.g. my-restaurant-app

  static bool get pushConfigured =>
      firebaseApiKey.isNotEmpty && firebaseAppId.isNotEmpty && firebaseSenderId.isNotEmpty && firebaseProjectId.isNotEmpty;
}
