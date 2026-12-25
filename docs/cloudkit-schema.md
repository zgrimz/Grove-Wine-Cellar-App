# CloudKit schema maintenance

iCloud sync mirrors the SwiftData store to the CloudKit container
`iCloud.xyz.grovehouse.grovewinecellar`. CloudKit needs to know the store's shape before it can
hold any data, and Production only accepts a shape that has been deployed to it.

## Creating the schema

Launch a **Debug** build with the argument `--initialize-cloudkit-schema` on a device or simulator
signed in to iCloud. In Xcode: Product → Scheme → Edit Scheme → Run → Arguments.

This maintenance mode creates the Development schema from `CellarStore.modelTypes`, using an empty
temporary store. It does not open the cellar or change the sync preference. The process prints
`CLOUDKIT_SCHEMA_INITIALIZATION_SUCCEEDED` or a failure, then exits. The code is compiled out of
Release builds (`Support/Store/CloudKitSchemaInitializer.swift`).

Remove the launch argument before running the app normally.

## Deploying it

After a successful run, open the container in [CloudKit Console](https://icloud.developer.apple.com/),
review **Deploy Schema Changes**, and deploy the schema to Production. Creating the schema does not
deploy it. An App Store or TestFlight build talks to Production, so sync fails there until this is
done.

Check that both record types, `CD_Wine` and `CD_WinePhoto`, are present, and that the photo's image
field has its asset variant (`CD_imageData_ckAsset`). Ordinary sample records may not populate every
storage variant, which is why the schema is created this way and not by adding a wine and syncing.

## When the model changes

Run it again, and deploy again, whenever a stored property of `Wine` or `WinePhoto` is added or
changed. CloudKit schemas only grow: a field deployed to Production can't be removed or have its
type changed, and devices on older versions of the app keep syncing against it. Add new properties
as optional or with a default, and leave old ones in place.
