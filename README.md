# Grove Wine Cellar

## About

Grove Wine Cellar is an iOS app for wine enthusiasts. It keeps a record of the wines you own, and can suggest which of them to open for a meal or an occasion.

## Features

- **A record of your cellar**: name, producer, vintage, region, varietal, color, style and sweetness, with the number of bottles, where they are, what they cost, when to drink them, and your own rating and notes
- **Label photos**: take a photo of the label or choose one from your library
- **Search, filter and sort**: search across every field, filter by color and style, sort by date added, name, producer, vintage or rating
- **Drinking a bottle**: one swipe takes a bottle off the count, and the last one moves the wine to Finished, so your history stays on record
- **iCloud sync**: optional, off by default, through your own iCloud account
- **Export**: your whole cellar as a CSV file
- **AI label recognition**: optional. Photograph a label and the app fills in the wine's details for you to review
- **AI sommelier**: optional. Ask for a wine from your own cellar to suit a dish or an occasion

The AI features are off by default and use your own Anthropic or OpenAI API key. See the [privacy policy](docs/privacy-policy.md) for exactly what is sent.

## Screenshots

These are from an earlier version and show the old layout.

<img src="https://github.com/user-attachments/assets/574f137c-2d49-4f5b-b347-a5a175b2320b" width="250"> <img src="https://github.com/user-attachments/assets/60550aa1-b602-4f1e-b282-a107e7dbc2db" width="250"> <img src="https://github.com/user-attachments/assets/1c6b2411-8509-419e-bb41-338f11788ac6" width="250">
<img src="https://github.com/user-attachments/assets/f8305551-9cfd-42cd-8d2e-994c4e6d6a61" width="250">



## Technical Details

- Swift and SwiftUI, for iPhone and iPad on iOS 17 or later
- SwiftData for storage, mirrored to CloudKit when iCloud sync is on
- API keys are kept in the device Keychain and sent only to their provider. The model list comes from the provider, so there are no model IDs built into the app
- No third-party dependencies, analytics or tracking

## Building

Open `GroveWineCellar.xcodeproj` in Xcode 16.1 or later and run the `GroveWineCellar` scheme. There are no package dependencies and no configuration files to add.

To run on a device under your own team, see the first section of the [release checklist](docs/release-checklist.md): the iCloud container has to exist before a device build will sign.

To use the AI features, open the Settings tab, turn on **Enable AI Features**, and paste an API key. The app loads the models that key can use and picks one for label scanning and one for pairing; you can change either.

Run the tests with `xcodebuild test -scheme GroveWineCellar -destination 'platform=iOS Simulator,name=<an iPhone>'`, or add `-only-testing:GroveWineCellarTests` for the unit tests alone. CI runs both on every push.

## Documentation

- [Privacy policy](docs/privacy-policy.md) (draft)
- [Release checklist](docs/release-checklist.md)
- [CloudKit schema maintenance](docs/cloudkit-schema.md)
