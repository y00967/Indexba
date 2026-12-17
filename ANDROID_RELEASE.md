# Android / Google Play preparation

Application:
- Display name: مستشارك
- Android package ID: `com.mstchrk.app`
- Production origin: `https://indexba.vercel.app`
- Web manifest: `https://indexba.vercel.app/manifest.json`
- TWA configuration: `/twa-manifest.json`

## Automated check

The GitHub Actions workflow at `.github/workflows/twa-validation.yml` runs Bubblewrap's PWA quality validation on demand and when core PWA files change.

## Remaining release requirements

1. Run the Bubblewrap validation and resolve every reported PWA quality issue.
2. Generate the Android TWA project using Bubblewrap and verify the generated Gradle project builds against compile/target SDK 36.
3. Create and securely back up the upload keystore. Never commit the keystore or passwords to this repository.
4. Build a signed Android App Bundle (AAB), not only an APK.
5. Obtain the SHA-256 fingerprint for the certificate used by the TWA and publish the matching Digital Asset Links JSON at:
   `https://indexba.vercel.app/.well-known/assetlinks.json`
6. Verify the Digital Asset Links association from Android tooling and test the signed app on a physical Android device.
7. Complete the Google Play listing, privacy policy, Data safety form, content rating, screenshots, and required testing/review steps in Play Console.

## Important

The TWA manifest contains the package ID and signing-key path only. It is not itself an Android project and does not produce an installable app. A Play-ready AAB must be built and signed with a protected upload key. Do not upload signing credentials to source control.
