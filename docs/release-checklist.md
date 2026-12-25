# Release checklist

What has to happen outside the code before Grove Wine Cellar can go to TestFlight or the App Store.
The app builds and its tests pass without any of this; these are the steps only the developer
account holder can take.

## Before the first build on a device

- [ ] **Create the iCloud container.** In Xcode, select the GroveWineCellar target → Signing &
      Capabilities → iCloud, and tick `iCloud.xyz.grovehouse.grovewinecellar` (use + to create it
      if it isn't listed). The entitlements file already names it, so until the container exists
      and is assigned to the app ID, signing for a device fails.
- [ ] **Confirm Push Notifications** appears under Signing & Capabilities. CloudKit uses silent
      pushes to deliver changes. The app never shows a notification or asks permission for one.

## Before turning sync on anywhere but your own devices

- [ ] **Create and deploy the CloudKit schema.** See [cloudkit-schema.md](cloudkit-schema.md).
      TestFlight and App Store builds use the Production environment, where sync fails until the
      schema is deployed.
- [ ] **Test sync on two devices** signed in to the same iCloud account: add a wine with a photo on
      one, see it on the other; edit and delete in both directions; turn sync off and on again.

## Test by hand

Automated tests cover the data rules, the store, the AI request and response handling, and the
main flow through the screens (add, drink, restore, edit, delete). They never call a real provider,
and they don't cover the camera, the photo picker or sync. With a real API key:

- [ ] Turn on AI features, paste a key, and check the model lists load for Anthropic and OpenAI.
- [ ] Scan a label with the camera and from the photo library, for a new wine and when editing one.
- [ ] Ask the sommelier for a food pairing and an occasion pairing, with and without a color.
- [ ] Try a wrong key, and Airplane Mode, and check the messages make sense.
- [ ] Run through the app on an iPad, in landscape, in Dark Mode, and at the largest text size.
- [ ] Run through the app with VoiceOver on.

## App Store Connect

- [ ] **Privacy policy URL.** Finish [privacy-policy.md](privacy-policy.md) (publisher name, contact
      address, effective date, remove the draft note) and host it. Put the address in App Store
      Connect and in `SettingsView.privacyPolicyURL`, which points at the copy on GitHub.
- [ ] **App Privacy answers.** "Data Not Collected", matching `Support/PrivacyInfo.xcprivacy`:
      nothing reaches the developer. Label photos and cellar contents go from the device to the
      user's own AI provider only after the in-app disclosure.
- [ ] **Age rating.** Answer the alcohol question in the age-rating questionnaire. The app
      references alcohol throughout.
- [ ] **Export compliance.** Already answered in the build: `ITSAppUsesNonExemptEncryption` is
      false, because the app uses only the encryption built into iOS.
- [ ] **Review notes.** The AI features need the reviewer's own API key, which they won't have.
      Give App Review a key with a small spending limit in the review notes, and say that AI is
      optional and off by default. Revoke the key after approval.
- [ ] **Name on the Home Screen.** The app is labelled with its target name, `GroveWineCellar`,
      which iOS truncates. Set a display name of about twelve characters or fewer in the target's
      General tab.
- [ ] **Screenshots** for iPhone and iPad, and the App Store description.

## Each release

- [ ] Bump `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`.
- [ ] If a stored property changed, create and deploy the CloudKit schema again before the build
      goes out.
- [ ] Update the privacy policy if what the app sends anywhere has changed.

## Decisions still open

- **License.** The repository is public and has no license, so nobody else has the right to use the
  code. Fuji Cookbook uses Apache-2.0.
- **App icon variants.** The icon has no dark or tinted version, so iOS generates them.
