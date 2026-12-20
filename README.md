# Guida

Find places on the UNILAG campus and follow clear steps to the door. Guida opens on search, needs no
account, and works without a connection.

## Status

Version 3.0 is being built. Working now: search, browsing by faculty, place details, step-by-step
directions, the offline campus map, saved and recent places, and light and dark themes on phones and
tablets.

The app checks for new places when it starts, but none are published yet.

Reports are sent to Firestore without a name or position. One made offline waits on the phone and is
sent when there is a connection.

App Check is built into the app but not switched on in Firebase yet.

Not built yet: optional sign-in. Most places still need written directions.

## Run it

You need Flutter 3.50 or newer.

```bash
flutter pub get
```

```bash
flutter run
```

Android release builds also need `android/key.properties` and the keystore it names in `android/app/`.
Neither is in git, so keep a separate backup of both.

## Check it

```bash
flutter analyze
```

```bash
flutter test
```

With a phone or simulator connected, this walks one full route:

```bash
flutter test integration_test
```

To check the Firestore rules and the publishing tool, with Java 21 or newer:

```sh
firebase emulators:exec --only firestore --project demo-guida "node --test tool/rules/firestore_rules.test.mjs && flutter test --concurrency=1 tool/test"
```

This uses a local copy of Firestore and never touches real data.

Every pull request runs these checks on GitHub, except the simulator test, and also checks the title,
scans for secrets and builds the Android app. See `.github/workflows/checks.yml`.

## Change the places

1. Edit [content/catalogue.json](content/catalogue.json).
2. Copy it to `assets/data/catalogue.json`.
3. Run `flutter test`. It rejects repeated IDs, missing text, positions outside campus and missing photos.

Keep existing IDs, because saved places depend on them.

### Publish them

`tool/publish.dart` sends the places to Firestore. The app picks them up the next time it starts.

1. Raise `version` and set `publishedAt` in the content.
2. Run `dart run tool/publish.dart`. It only checks the content and needs no connection.
3. Install the [Google Cloud CLI](https://cloud.google.com/sdk/docs/install) and run `gcloud auth login`,
   with an account that may edit the Firebase project.
4. Run `dart run tool/publish.dart --to guida-a3f67`. It lists what is new, changed and removed, and
   publishes only after you type the project name.

All changes arrive together or not at all. A version that is already published is refused, so to undo an
update, publish the earlier content with a higher version.

## Switch on App Check

App Check limits Firestore to the real app. Do these in order:

1. In the Firebase console, under App Check, register the iPhone app with App Attest, and the Android
   app with Play Integrity. Android needs the SHA-256 fingerprint of the Play signing key, and the
   Firebase project linked in the Play Console.
2. Release the app, then watch the App Check numbers for Firestore.
3. Enforce it for Firestore once nearly all requests are verified. Older versions of the app then stop
   getting new places and sending reports.

Simulators and debug builds print a debug token. Add it under "Manage debug tokens" to use them after
that. Keep the token private, and never put it in git.

## Documents

- [Requirements](docs/requirements.md)
- [User experience](docs/ux.md)
- [Architecture](docs/architecture.md) and [decisions](docs/adr/)
- [Visual design](docs/design.md)

## Credits

Map data © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors. Text is set in
Overpass, under the [SIL Open Font License](assets/fonts/OFL.txt).
