# Grove Wine Cellar Privacy Policy

> **Draft, not yet in force.** This was written from what the app's code does and has not had legal
> review. Before the app is released, confirm the publisher's name, add a contact address and an
> effective date, and remove this note. See the [release checklist](release-checklist.md).

**Effective date:** to be set at release

Grove Wine Cellar is an iOS app for keeping a record of the wines you own and getting pairing
suggestions from them. This policy explains how information is handled when you use it.

## 1. The short version

- **Your cellar stays on your device.** There is no account to create, and we run no server that
  receives your wines, notes or photos. The app contains no advertising, tracking, analytics or
  crash-reporting service.
- **Information leaves your device only when you start it:** by turning on AI features, which send
  label photos and the contents of your cellar to the AI provider you chose; by turning on iCloud
  sync, which copies your cellar to your own iCloud account; or by exporting your cellar yourself.
  Whoever receives it handles it under their own terms.
- **We do not sell personal information** or share it for advertising.

## 2. What this policy covers

This policy covers Grove Wine Cellar as distributed through the App Store and TestFlight.

It does not cover builds made by others from the published source code, or other companies'
services: Apple (the App Store, iCloud, backups and TestFlight) and the AI provider you configure
each handle information under their own terms.

## 3. Information on your device

The app stores its information on your device:

- **Your cellar:** each wine's name, producer, vintage, region, varietal, color, style, sweetness,
  notes, number of bottles, location, price, drinking window, rating, the dates it was added and
  finished, and the label photo you attach.
- **Settings:** whether iCloud sync and AI features are on, the AI provider and models you chose,
  and the list of models your provider offered.
- **Credentials,** in the iOS Keychain: AI API keys you enter.

Like other iOS apps, the app's local data can be included in device and iCloud backups under your
Apple settings. Keychain items use a device-only protection setting intended to keep them from
syncing through iCloud Keychain or transferring through a backup restore. They can remain on the
device after you delete the app (Section 9).

## 4. Permissions the app asks for

- **Camera.** Asked for when you choose to take a photo of a label. The app takes a photo only when
  you press the shutter.

When you choose a photo from your library, the iOS photo picker gives the app only the photo you
select, so the app does not ask for access to your photo library.

The app requests no other permissions. It does not use location, contacts, the microphone or
Bluetooth. When iCloud sync is on, background activity is limited to receiving silent CloudKit
notifications to fetch changes to your cellar from your iCloud account.

## 5. Optional AI features

AI features are off by default. They work with your own account and API key with an AI provider,
currently Anthropic or OpenAI. To use them, you turn them on in Settings, confirm the in-app
disclosure, and enter your API key.

**What is sent.**

- **Label scanning.** When you attach a new photo to a wine, the photo is sent, with instructions
  for reading the label, directly from your device to your provider. The app resizes and re-encodes
  the image first and does not copy the original file's metadata, such as location, into it.
  Anything visible in the photo is visible to the provider.
- **Pairing.** When you ask the sommelier for a recommendation, the app sends what you typed and a
  list of the wines in your cellar that have a bottle left. For each wine that list includes its
  name, producer, vintage, color, style, sweetness, region, varietal, drinking window, number of
  bottles, your rating and your notes. Label photos, prices and locations are not sent.

Setting up or refreshing AI features also contacts your provider to list the models available to
your account. Those requests carry your API key but no photos or cellar contents. Like any internet
request, these requests carry standard connection information such as your IP address.

**Your AI provider, account and API key.** You obtain your own API key, enter into your own
agreement with the provider, and use the provider through your own account. The provider handles
your requests under the terms, data-handling policies and retention practices that apply to that
account. We do not receive the photos you scan, your cellar, the provider's responses, or your API
key.

Review the provider's current API information before using these features:

- [Anthropic: API and data retention](https://platform.claude.com/docs/en/manage-claude/api-and-data-retention)
- [OpenAI: API data controls](https://developers.openai.com/api/docs/guides/your-data)

**Your keys.** API keys are stored in the iOS Keychain with a device-only protection setting. Each
key is sent only to the provider it belongs to. Turning AI features off stops new requests but
keeps your keys and model choices. You can delete your stored keys from the device at any time in
Settings → Delete API Keys. Neither undoes requests already made; to revoke a key completely, also
revoke it in your provider account.

## 6. Optional iCloud sync and Apple backups

iCloud sync is off by default. If you turn it on, the app uses Apple's CloudKit service to sync
your cellar, including label photos, through your own iCloud account. This information is kept in
your private iCloud database. We cannot access, retrieve or delete it. The change takes effect when
you restart the app.

API keys and AI settings are not part of sync.

Turning sync off stops this device from syncing. It does not delete what is already in iCloud or on
another device. To delete the app's data from iCloud, use Apple's iCloud storage management.

Apple's device and iCloud backups are separate from sync. They may include the app's local data
under your Apple settings, even when sync is off. Apple's terms govern both sync and backups.

## 7. Files you export

Settings → Export Cellar as CSV creates a spreadsheet of every wine on record, with your notes and
without photos. It is a copy you create and place yourself, through the iOS share sheet. The app
does not send it anywhere.

## 8. Information from Apple

Grove Wine Cellar has no analytics or crash-reporting service of its own. Apple may separately make
crash reports and aggregated usage information available to developers under your Apple settings.
You can manage this in iOS Settings → Privacy & Security → Analytics & Improvements. If you use a
TestFlight build, Apple may also make beta information available to us, such as feedback you
submit and crash reports.

## 9. Your controls

- **AI features switch.** Off stops all AI requests. Keys and model choices are kept.
- **Delete API Keys.** Removes stored provider keys and model choices from the device.
- **iCloud Sync switch.** Off stops syncing from this device after a restart. Section 6 explains
  how to delete iCloud data.
- **Deleting a wine.** Removes it and its photo from your cellar, and from iCloud if sync is on.
- **Deleting the app.** Removes its local data. Keychain items, meaning API keys, can survive
  deletion. Use Delete API Keys before you delete the app, or reinstall it to do so.

## 10. Age

Grove Wine Cellar is about wine and is intended for adults of legal drinking age where they live.
It is not directed to children, and we do not knowingly collect personal information from them.

## 11. Changes to this policy

This policy describes the app as of its effective date. When a change affects how the app handles
information, we will update this policy and its effective date, and note material changes in the
app's release notes.

## 12. Contact

To be added before release.
