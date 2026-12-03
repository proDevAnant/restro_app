# Restaurant App (Flutter) – Customer + Delivery Partner

One Android app with two roles. The server decides the role at login:

| Login with… | Opens |
|---|---|
| A customer mobile number | **Customer app**: menu, cart, checkout, saved addresses with map pin, live order tracking on a map, delivery OTP, UPI payment, reorder, table booking, Hindi/English menu |
| A delivery partner mobile number (added in Admin → **Delivery Partners**) | **Delivery app**: Online/Offline switch, live GPS sharing, new order alerts, accept, pick up, navigate, deliver with OTP, cash to collect, earnings |

All data comes from your website's database through `https://YOUR-SITE/api/v1/...`.
The app never connects to MySQL directly (that would expose your DB password).

---

## 1. One-time computer setup (Windows)
1. Install **Flutter 3.24 or newer**: https://docs.flutter.dev/get-started/install/windows/mobile
2. Install **Android Studio** (it includes the Android SDK). Open it once and finish the setup wizard.
3. Open Command Prompt and run `flutter doctor`. Fix anything marked ❌ (usually `flutter doctor --android-licenses`, then press `y`).

## 2. Set your website address
Open `lib/config.dart` and change:
```dart
static const String baseUrl = 'https://civil-darkseagreen-squirrel-14.hostingersite.com';
static const String appName = 'Restaurant';
```
Use your real domain when you have one. No `/` at the end.

## 3. Create the Android project & check the code
Double-click **`setup_windows.bat`** (Mac/Linux: `./setup.sh`). It:
- creates the `android/` build files around the app code (your `lib/`, `pubspec.yaml` and `AndroidManifest.xml` are kept),
- downloads the packages (`flutter pub get`),
- runs `flutter analyze`. **If it shows any `error`, copy the error lines and send them to me.**

## 4. Run on your phone
On your phone, turn on **Developer options → USB debugging**, connect the USB cable, then run:
```
flutter run
```

## 5. Build the APK to share
```
flutter build apk --release
```
APK: `build\app\outputs\flutter-apk\app-release.apk`. Share it on WhatsApp or upload it to your website.
For the Play Store, use `flutter build appbundle` (needs a signing key; see https://docs.flutter.dev/deployment/android).

## 6. Change the app name & icon for each restaurant
- **Name:** `android/app/src/main/AndroidManifest.xml` → `android:label="Restaurant"`
- **Icon:** replace the `ic_launcher.png` files in `android/app/src/main/res/mipmap-*/`, or use the `flutter_launcher_icons` package.
- **Colours** come automatically from Admin → Settings → Branding (accent colour).

## 7. Server checklist (website admin)
1. Run `mobile-app-update.sql` once in phpMyAdmin.
2. Admin → **Delivery Partners** → add each rider (name, mobile, password). They log in to the app with these.
3. Admin → Settings → Ordering & Tax → enter the **restaurant latitude/longitude** (for the map), the payout per delivery, and the "self-accept" option.
4. The restaurant still accepts orders in Admin as usual. Online riders then see the order and tap **Accept**, or you assign a rider from the order page.

## How a delivery works
1. The customer orders in the app and gets a **4-digit delivery OTP**.
2. The restaurant accepts the order in Admin (with the sound alert).
3. A rider accepts it (or Admin assigns one) → **Picked up** → the customer sees the rider moving on the map (updated every 10–15 s).
4. At the door, the rider enters the customer's OTP → **Delivered**. Cash orders are marked paid automatically.

## Notes
- Updates arrive while the app is open (refresh every 10–15 seconds). Push notifications while the app is closed need Firebase and can be added later.
- Payments in the app: Cash and UPI (the customer pays with any UPI app and sends the UTR). Card/Razorpay works on the website.
- Maps use free OpenStreetMap tiles. For very heavy use, switch to a paid tile provider later.

## Push notifications (Firebase) – app band ho tab bhi alert

1. https://console.firebase.google.com → **Add project** (Analytics off) → project bana lo.
2. Project me **Android app add karo** → package name: `com.restro.restro_app` → Register → `google-services.json` download karo.
3. Us file me se 4 values `lib/config.dart` me bharo:
   - `firebaseApiKey`    = `"current_key"`
   - `firebaseAppId`     = `"mobilesdk_app_id"`
   - `firebaseSenderId`  = `"project_number"`
   - `firebaseProjectId` = `"project_id"`
4. Firebase → ⚙️ Project settings → **Service accounts** → **Generate new private key** → JSON file download hogi.
   Isko rename karke `firebase-service-account.json` banao aur Hostinger File Manager me
   `public_html/config/` me upload karo. (Ye secret file hai – chat/GitHub par kabhi mat daalna.)
5. Website admin → Settings me "Push notifications: Active" dikhega.
6. `update_github.bat` chalao → Codemagic naya APK bana dega.

## Owner login (same app)
Login screen par owner ka mobile number **ya** email + website admin wala password daalo.
Naya order aate hi lagataar alarm bajega jab tak Accept / Reject na ho.
