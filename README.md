# Medication Reminder App

A cross-platform Flutter app that helps you keep track of daily medications, dosages, meal relations, recurring DST-safe alarms, Indian & global medicine lookup (barcode + ML Kit OCR), on-device PDF exports, low-stock alerts, adherence streaks, and explicit-consent caregiver sharing.

## Consent Flow & Data Retention

- **Privacy by default:** Sharing is strictly **OFF** by default. No medication names, scheduled times, or personal details are logged to console, analytics, or crash reports.
- **Explicit invitations:** Every caregiver grant is created explicitly by the owner with a specific scope (`view_schedule`, `view_adherence`, or `receive_missed_alerts`). Caregiver email/phone contacts are stored strictly as **SHA-256 hashes**.
- **Single-use 72-hour links:** Invitations use a SHA-256 hashed single-use token that expires automatically after **72 hours**.
- **Immediate revocation & cache purge:** Owners can revoke any grant in one tap. Revocation writes an immutable `ConsentRecord` (`revoked`), immediately blocks server-side access via `firestore.rules`, and purges locally cached shared data on next app open or sync.
- **Missed-dose alert privacy:** Alerts sent under `receive_missed_alerts` send only `"A scheduled dose was missed."` with **no medication name**, unless the owner explicitly enables name inclusion for that grant.
- **PDF export privacy:** Schedule PDFs (`medschedule_YYYYMMDD.pdf`) are generated **100% on-device** with no medication names in the filename. Only the export timestamp and range are written to the audit log.
- **Data retention:** User data persists locally (and in the user's private `users/{uid}` Firestore path when signed in) until the user deletes a medication, revokes a grant, or deletes their account. Safety snapshots (`safety_backup_v1`) are overwritten automatically before each import or schema migration.
