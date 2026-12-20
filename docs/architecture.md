# Guida 3.0 architecture

Status: approved 2026-12-18. It implements the [requirements](requirements.md) and
[user experience](ux.md). Reasons and alternatives are in [adr](adr/).

## System

```mermaid
flowchart LR
  subgraph Maintainer
    Content[content/ JSON and photos] --> Tool[Validate and publish tool]
  end
  subgraph Firebase
    FS[(Firestore)]
    ST[(Storage, optional)]
    AU[Auth, optional for users]
    CR[Crashlytics]
  end
  subgraph App[Guida app]
    Seed[Built-in data and campus map]
    Repo[Repositories]
    UI[Screens]
    Seed --> Repo
    Repo --> UI
  end
  Tool -->|publish| FS
  Tool -->|photos| ST
  Tool -->|build| Seed
  FS --> Repo
  ST --> Repo
  AU --> Repo
  Repo -->|reports, saved places| FS
  UI -->|crashes| CR
  UI -->|position and destination| Roads[Campus roads on the phone]
```

There is no custom server. The app needs no paid Google API, so the Places and Sheets keys
disappear from it. Firebase client keys remain, which is normal, and must be restricted.

## App layers

| Layer | Responsibility | May use |
| --- | --- | --- |
| `features/` | Screens and their view models (Riverpod notifiers) | `domain`, `data` repositories, `core` |
| `data/` | Repositories, plus services wrapping Firebase, location and storage | `domain`, `core` |
| `domain/` | Immutable models and pure logic such as search | Dart only |
| `core/` | Theme, shared widgets, routing, results and errors | Nothing above it |

Widgets never call Firebase or location services directly. Today `core/util` imports from `src/`;
that dependency must be reversed.

```text
lib/
  main.dart
  app.dart
  core/        theme/  widgets/  routing/  result.dart
  domain/      place.dart  walking_route.dart  building.dart  place_search.dart
  data/
    catalogue/   catalogue_repository.dart  firestore_catalogue.dart  seed_catalogue.dart
    saved/       saved_places_repository.dart
    reports/     reports_repository.dart
    location/    location_service.dart
    auth/        auth_repository.dart
  features/
    find/  department/  place/  directions/  map/  saved/  settings/  account/
content/       source data for places
tool/          validate, build and publish content
assets/        seed data and campus map
test/          mirrors lib/
integration_test/
```

## Loading campus data

```mermaid
sequenceDiagram
  participant UI
  participant Repo as Catalogue repository
  participant Local as Cache or built-in copy
  participant FS as Firestore
  UI->>Repo: watch catalogue
  Repo->>Local: load newest valid copy
  Local-->>UI: show immediately
  Repo->>FS: read catalogue/meta
  alt newer version
    Repo->>FS: read buildings and departments
    FS-->>Repo: new data
    Repo->>Repo: check completeness and format
    Repo-->>UI: replace content
  else same version or offline
    Repo-->>UI: keep content, report status
  end
```

- The newer of the last update and the built-in copy wins, so the first launch works offline.
- The app keeps its own checked copy of an update. It does not rely on the Firestore cache.
- The check runs once each time the app starts, after the first screen.
- Directions that are already open keep their steps until they are closed.
- An unchanged catalogue costs one document read per check.
- An incomplete or invalid update is rejected and the previous copy stays.
- Search runs in memory on the phone, so it needs no search service.

## Data model

| Path | Contents | Client access |
| --- | --- | --- |
| `catalogue/meta` | `version`, `schema`, `publishedAt`, `departmentCount` | Read |
| `catalogue/buildings` | Building names, other names, coordinates | Read |
| `departments/{id}` | Name, faculty, version and places with routes | Read |
| `users/{uid}/saved/{placeId}` | `savedAt` | Owner only |
| `reports/{id}` | Place, route, step, kind, note, app version, created time | Create only |

```json
{
  "id": "eng-elt",
  "name": "Engineering Lecture Theatre",
  "aliases": ["ELT"],
  "buildingId": "engineering",
  "floor": "Ground",
  "photo": null,
  "routes": [
    {
      "id": "from-sees-cabin",
      "from": { "label": "SEES cabin", "lat": null, "lng": null },
      "steps": [
        { "text": "Walk straight past the garden on your left", "turn": "straight", "metres": 40, "photo": null }
      ]
    }
  ]
}
```

The values above illustrate the shape and are not verified campus data.

- IDs never change, because saved places and links depend on them.
- `turn` is one of `straight`, `left`, `right`, `slightLeft`, `slightRight`, `upstairs`, `downstairs`, `enter`, `arrive`. Unknown values fall back to text only.
- When coordinates are missing, hide **Take me to the start** and **Show on map**.
- A Firestore document can hold 1 MiB. The publish tool fails at 500 KB, well before that limit.
- `photo` is a path, not a web address, so photos can move from the app to Storage without changing content.

## Publishing

1. Edit `content/`, including coordinates and photos.
2. `tool/` validates IDs, required text, turns, coordinates within campus and photo files.
3. Review the change in a pull request.
4. Publish everything in one atomic write, so no half-finished version exists. Every document carries the version, so the app can tell when an update arrived while it was reading.
5. Rebuild the built-in copy for the next app release.

`tool/publish.dart` does this, with the maintainer's own Google sign-in. No service account key goes in the repo.

## Security and privacy

- Campus content is public to read and closed to client writes.
- Reports accept only known fields with length limits. They hold no name, email or position.
- A report is kept on the phone until Firestore accepts it. Its ID is made on the phone, so a repeated
  try cannot store it twice. One that is refused five times is dropped.
- App Check limits use to the real app, with Play Integrity on Android and App Attest on iPhone. It
  reduces abuse but does not replace security rules. It has no effect until it is enforced in Firebase.
- A report refused while App Check does not accept the phone is kept, and not counted as refused.
- Rules are tested in the Firebase emulator before deployment.
- Location is "while using" only. Remove `ACCESS_BACKGROUND_LOCATION` and the iOS "always" text, and add `ACCESS_COARSE_LOCATION`.
- Crash reports must not include search text, notes or position.

## Failure handling

Places are always available, so a failed update never blocks a screen. Settings shows the result:

```dart
enum UpdateStatus { notChecked, checking, upToDate, failed }
```

## Dart and Flutter

Target the installed stable versions: Flutter 3.50 and Dart 3.14 (`sdk: ^3.14.0`).

| Feature | Since | Use in Guida |
| --- | --- | --- |
| Primary constructors | Dart 3.13 | Models and simple widgets |
| Private named parameters | Dart 3.12 | Injected dependencies |
| Dot shorthands | Dart 3.10 | Enums, alignment, colours |
| Sealed classes, records, patterns | Dart 3.0 | Results, parsing, exhaustive states |
| `material_ui` and `cupertino_ui` packages | Flutter 3.47 | Replace the deprecated built-in imports |

Promotion of `this` arrives in Dart 3.15, which is newer than the installed version, so leave it out.

### Packages

| Action | Packages |
| --- | --- |
| Keep and upgrade | `flutter_riverpod`, `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_crashlytics`, `geolocator`, `shared_preferences` |
| Add | `material_ui`, `go_router`, `wakelock_plus`; later `firebase_app_check` |
| Add only with Storage | `firebase_storage`, an image cache |
| Remove | `flutter_screenutil`, `cherry_toast`, `loading_indicator`, `ionicons`, `flutter_hooks`, `equatable`, `flutter_polyline_points`, `geocoding`, `uuid`, `dio`, `pretty_dio_logger`, `json_annotation`, `json_serializable`, `build_runner`, `cupertino_icons` if unused |

Firebase packages move up a major version, so their change notes need checking during the upgrade.

## Testing

| Level | Covers |
| --- | --- |
| Unit | Search, parsing, version choice, saved-place merge, publish validation |
| Widget | Every state in the UX state table, at 200% text and all three widths |
| Rules | Allowed and refused reads and writes in the emulator |
| Integration | Find to arrival in flight mode, on iOS and Android |
| Manual | A real walk, sunlight, TalkBack, VoiceOver, a mid-range Android phone |

## Delivery order

Each line is one or more small pull requests.

As of 2026-12-19, steps 1, 2, 4, 5 and 7 are built. In step 3 the app's format, checks and built-in
copy exist, but the sheet has not been exported. Step 6 has tested rules, a
publishing tool, updates in the app and sending reports. The rules are live, but no places are
published yet. App Check is built into the app, but the apps are not registered and it is not enforced. Steps 8 and 9 have not started.

1. **Baseline:** commit the pending folder move and logo, make the app compile again, add CI and real tests.
   Two blockers were confirmed on 2026-12-18 with Flutter 3.50: `ionicons` 0.2.2 does not compile, and
   Gradle 8.13 does not support the Java 25 used for the build. Replacing `ionicons` with built-in icons
   fixed the first in a scratch copy.
2. **Upgrade:** Flutter 3.50, Dart 3.14, Material packages, dependency clean-up.
3. **Content:** export the sheet, define `content/`, build the validator and the built-in copy.
4. **Foundation:** layers, routing, theme from the approved redesign.
5. **Find and directions:** the core flow, working entirely offline.
6. **Firestore:** rules, publishing, updates and reports.
7. **Map:** run the trial in ADR 2, then build it.
8. **Account sync:** optional sign-in and account deletion.
9. **Release:** accessibility, device tests, store details, then retire the Apps Script.

## Main risks

| Risk | Response |
| --- | --- |
| Directions are incomplete or wrong | Audit content first; launch with fewer, verified places |
| Starting points lack coordinates | Collect them on campus before enabling the link |
| The map is slow on cheaper phones | Test on one, then move to `maplibre` if needed (ADR 2) |
| Old app versions still use the sheet | Keep the Apps Script until usage ends |
| Reports attract spam | App Check, field limits, and the option to switch reports off |
