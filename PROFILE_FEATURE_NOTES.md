## Profile Screen & Input Text Fix (Concise Notes)

- Implemented professional Profile screen with account and app sections, language switcher, and logout.
  - New: `lib/screens/profile/profile_screen.dart`
  - Route: `/profile` registered in `lib/routes/app_router.dart`
  - Entry point: Home menu → Profile now navigates to the new screen.

- Internationalization (i18n):
  - Added GetX translations for English and French.
  - Keys defined in `AppTranslations` inside `lib/main.dart`.
  - Language switcher in Profile bottom sheet updates locale via `Get.updateLocale`.

- Fixed uppercase input issue:
  - Switched body font to Inter for legibility and proper casing.
  - Kept BebasNeue only for headline/display styles to retain brand feel.
  - Change in `lib/theme/theme.dart` ensures TextField input shows normal casing.
  - `CustomTextField` already defaults to `TextCapitalization.none`.

- Touch points updated:
  - `lib/routes/app_router.dart`: new route constant and GetPage for Profile.
  - `lib/screens/home/home_screen.dart`: Popup menu now navigates to `/profile`.

- No new dependencies required. Lints are clean.

How to test
- From Home menu (⋮) choose Profile → verify user info, edit display name, change language EN/FR, and logout dialog.
- In Login/Register inputs: type lowercase text → ensure it remains lowercase.

