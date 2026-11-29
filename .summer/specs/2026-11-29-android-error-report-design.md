# Android error reporting design

## Goal

Hide Flutter's debug banner in the Android app and turn the bug icon into a
safe, user-initiated way to report an error to `alejandroid80/lazo`.

## User experience

- Set `debugShowCheckedModeBanner` to `false` on the mobile `MaterialApp`.
- Keep the bug-report icon, but label it “Reportar un error”.
- Tapping it opens a dialog with a required, multiline description field and
  explains that GitHub will open so the user can review and submit the report.
- The primary action opens a prefilled GitHub issue in the external browser.
  The user must be signed in as needed and press GitHub's Submit button.
- If the browser cannot be opened, show an actionable error and preserve the
  entered description so the user can retry.

## Report contents and privacy

The issue title is a concise Android error-report title. The body contains the
user-entered description and the Lazo app version and Android version. Do not
attach photos, filenames, local paths, pairing tokens, PC addresses, or logs.
The app does not send anything to GitHub without the user's final confirmation
in GitHub.

## Implementation boundary

Use the GitHub issue composer for the existing repository. Build the issue URL
with encoded title and body fields and launch it externally; do not embed a
GitHub token or add an automatic issue-creation backend. Obtain the app and OS
versions from platform package/device information rather than hard-coding
version strings.

## Validation

- Widget tests confirm the debug banner is disabled and the report action opens
  the form.
- Form validation rejects an empty description.
- A URL-construction test verifies the issue target and encoded, privacy-limited
  contents.
- Browser-launch failure is surfaced while retaining the user's text.
- Run the mobile test suite, analyzer, and build an Android APK.
