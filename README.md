# Guida

Find places on the UNILAG campus and follow clear steps to the door. Guida opens on search, needs no
account, and works without a connection.

## Status

Version 3.0 is being built. Working now: search, browsing by faculty, place details, step-by-step
directions, the offline campus map, saved and recent places, and light and dark themes on phones and
tablets.

Not built yet: updates from Firestore, sending reports, and optional sign-in. Reports are kept on the
phone until then. Most places still need written directions.

## Run it

You need Flutter 3.50 or newer.

```bash
flutter pub get
```

```bash
flutter run
```

Android release builds also need `android/key.properties`, which is not in git.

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

## Change the places

1. Edit [content/catalogue.json](content/catalogue.json).
2. Copy it to `assets/data/catalogue.json`.
3. Run `flutter test`. It rejects repeated IDs, missing text, positions outside campus and missing photos.

Keep existing IDs, because saved places depend on them.

## Documents

- [Requirements](docs/requirements.md)
- [User experience](docs/ux.md)
- [Architecture](docs/architecture.md) and [decisions](docs/adr/)
- [Visual design](docs/design.md)

## Credits

Map data © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors. Text is set in
Overpass, under the [SIL Open Font License](assets/fonts/OFL.txt).
