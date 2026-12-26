# MedPulse Release, Security & Attribution Setup

## 1. In-App Updates (No Reinstall Required)
Once builds are signed with your **permanent release keystore**, Android allows direct in-place upgrades without uninstalling previous versions.

`lib/services/app_update_service.dart` checks the latest public GitHub Release (`releases/latest`) on launch. Whenever you push a tag like `v1.0.1`, GitHub Actions builds and publishes the signed APK to that release, and existing users see an in-app **Update** banner pointing directly to the APK download.

## 2. GitHub Secrets Required
Add these under **GitHub Repository -> Settings -> Secrets and variables -> Actions**:

| Secret | Purpose |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64-encoded `.jks` permanent signing keystore |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Key alias inside the keystore |
| `ANDROID_KEY_PASSWORD` | Private key password |
| `GCP_WIF_PROVIDER` | Workload Identity Federation provider resource name (no JSON key needed) |
| `GCP_SERVICE_ACCOUNT` | Service account email with Firebase App Distribution Admin & Crashlytics Admin |
| `FIREBASE_APP_ID` | Android App ID (`1:254611852351:android:68f29a3262ff06de173c8a`) |
| `FIREBASE_TESTER_GROUP` | Optional App Distribution tester group alias (defaults to `testers`) |

> Register the permanent keystore's SHA-1 and SHA-256 fingerprints once in **Firebase Console -> Project Settings -> Android app** so Google Sign-In works across every future update.

## 3. Security & App Check
- **R8 minification & resource shrinking** are enabled in `android/app/build.gradle.kts` with keep rules in `android/app/proguard-rules.pro`.
- **No secrets in the APK:** all signing and deployment credentials live strictly in GitHub Secrets / WIF.
- **Authorization** is enforced server-side in `firestore.rules`.
- **App Check:** `TelemetryService` activates `AndroidPlayIntegrityProvider` for release builds and `AndroidDebugProvider` when `APP_CHECK_DEBUG=true` (for CI/local debug).
  - For sideloaded APKs outside Google Play, keep App Check in **Monitor** mode in Firebase Console first to verify token validity before switching to **Enforce**.

## 4. Privacy-Safe Analytics, Crashlytics & Partner Tracking
`TelemetryService` enforces a strict allowlist of event names (`app_opened`, `onboarding_auth_shown`, `onboarding_guest_chosen`, `auth_signed_in`, `medication_added`, `dose_logged`, `pdf_exported`, `caregiver_invite_created`, `caregiver_invite_accepted`, `update_banner_shown`, `update_download_clicked`, `partner_code_attributed`). **No medication names, dosages, compositions, times, emails, phone numbers, or personal health data are ever sent.**

### Download Page Click Tracking per Partner
On your public download page, read `?partner=CODE` and record download clicks with a privacy-safe event (no PII):
```html
<script>
  const partner = (new URLSearchParams(location.search).get('partner') || 'direct')
    .toUpperCase().replace(/[^A-Z0-9_-]/g, '').slice(0, 24) || 'DIRECT';
  function trackDownloadClick() {
    // Replace with your analytics endpoint or gtag('event', 'apk_download_click', { partner_code: partner })
    console.info('download_click', { partner_code: partner });
  }
</script>
```
Users can enter the same optional **Partner code** inside the app's welcome/sign-in screen to attribute installs cleanly.
