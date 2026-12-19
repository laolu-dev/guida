# ADR 2: Offline campus map first, walking routes later

Status: accepted 2026-12-18, subject to the trial below. [ADR 6](0006-walking-in-the-app.md) replaces
the parts about the phone's map app and leaving walking routes out.

## Context

The previous map was removed, leaving a blank screen. The map must work offline and should not need
a paid key.

OpenStreetMap was checked on 2026-12-18 for longitude 3.385 to 3.405 and latitude 6.506 to 6.526.
This area includes streets around the campus:

| Data | Found |
| --- | --- |
| Buildings | 3,314 outlines, 31 with names |
| Footways and paths | About 1 km in total |
| Mapped entrances | 1 |

## Decision

- Show a campus map built into the app, using `maplibre` and an OpenStreetMap extract.
- Take place names and positions from Guida's own content.
- Use written directions for the final approach, and the phone's map app to reach the start.
- Leave walking routes out of 3.0. Add them on the phone once campus paths have been surveyed.

## Trial before building

Use `maplibre` if all of these hold on one real iPhone and one mid-range Android phone:

1. The map opens in flight mode on a fresh install.
2. The map file adds less than 10 MB.
3. Moving the map stays smooth with every place shown.
4. Map text loads offline.

Otherwise use `flutter_map` with building outlines drawn from a file.

## Built in 3.0

The first build uses neither package. Flutter draws the campus shapes straight from a 55 KB file, as the
approved prototype did. This needs no extra dependency and no map text to load, so points 1, 2 and 4
hold by design. Point 3, smooth movement on a mid-range Android phone, is still to be tested. Move to
`maplibre` if it fails, or when the map needs more detail than these shapes.

## Consequences

- The map must credit OpenStreetMap, and changes to its data follow its licence.
- Contributing missing names and paths to OpenStreetMap would also help other apps.

## Alternatives

- **Google Maps:** familiar, and the mobile map itself is listed as free. It needs a key and
  billing, gives no control over offline use, and its campus path coverage was not checked.
- **Mapbox:** strong offline support, but needs an account and token.

Sources checked 2026-12-18: [OpenStreetMap](https://www.openstreetmap.org/copyright),
[maplibre](https://pub.dev/packages/maplibre),
[Google Maps pricing](https://developers.google.com/maps/billing-and-pricing/pricing).
