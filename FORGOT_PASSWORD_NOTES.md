## Forgot Password Flow (Concise Notes)

- New screen: `lib/screens/auth/forgot_password_screen.dart`
  - Collects email, calls `AuthService.sendPasswordResetEmail`, then returns to Login.
- Routes: added `/forgot-password` in `lib/routes/app_router.dart`.
- Login: "Forgot Password?" now navigates to `/forgot-password`.
- Service: added methods in `lib/services/auth_service.dart`
  - `sendPasswordResetEmail(email)` — sends Firebase reset link.
  - `updatePasswordWithReauth(currentPassword, newPassword)` — reauth + update for logged-in email/password users.
- Profile: "Change password" now opens a dialog and updates password using the method above.
- i18n: added keys in `AppTranslations` (`lib/main.dart`) for EN/FR.

How to test
- On Login → tap "Forgot Password?" → enter email → confirm snackbar + email received.
- On Profile → Change password → reauth and update; handles mismatch/weak password errors.

