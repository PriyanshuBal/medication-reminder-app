# Connecting Firebase (Auth + Offline-First Firestore)

The app is already architected with:
- Clean `MedicationRepository` contract (`lib/repositories/medication_repository.dart`)
- Drop-in `CloudSyncAdapter` interface (`lib/services/sync_coordinator.dart`) for **anonymous start + optional Email/Password linking**
- Least-privilege `firestore.rules` ready to deploy (`firebase.json`)
- Versioned local backup/export/import + automatic safety snapshot (`lib/services/storage_service.dart`)

## Steps to Connect Your Firebase Project

1. **Create a Firebase Project** at https://console.firebase.google.com/ (e.g., `medication-reminder-prod`).
2. **Enable Auth & Firestore**:
   - **Authentication → Sign-in method**: enable **Anonymous** and **Email/Password**.
   - **Firestore Database → Create database** (Production mode).
3. **Register Android App**:
   - Package name: `com.medreminder.medication_reminder_app`
   - Download `google-services.json` and place it at `android/app/google-services.json`.
   - Deploy `firestore.rules` using the Firebase Console Rules tab or:
     ```bash
     npx -y firebase-tools@latest deploy --only firestore:rules --project <YOUR_PROJECT_ID>
     ```
4. **Add Packages & Generate `firebase_options.dart`**:
   ```powershell
   flutter pub add firebase_core firebase_auth cloud_firestore
   dart pub global activate flutterfire_cli
   flutterfire configure --project=<YOUR_PROJECT_ID>
   ```
5. **Implement `FirebaseSyncAdapter`**:
   - Implement `CloudSyncAdapter` (`lib/services/sync_coordinator.dart`) using `FirebaseAuth.instance` and `FirebaseFirestore.instance` (with `Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED)`).
   - Pass it into `MedicationController(cloudSyncAdapter: FirebaseSyncAdapter())` in `lib/main.dart`.
   - For GitHub Actions APK builds, store the contents of `google-services.json` in a repo secret (`GOOGLE_SERVICES_JSON`) and decode it in `.github/workflows/build-apk.yml` before `flutter build apk --release`.
