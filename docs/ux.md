# Guida 3.0 user experience

Status: approved 2026-12-18. This sets structure and behaviour. The look is in
[design](design.md). Requirement IDs refer to [requirements](requirements.md).

## Scene of use

Someone is standing outdoors in bright sun, running late, holding a phone in one hand with weak
data. The interface must be readable at a glance and quick to resume after looking up.

## Principles

1. **Search comes first.** The user knows where they need to be, so ask for that immediately.
2. **One instruction at a time.** Large text, one action, nothing competing with it.
3. **Start from somewhere real.** Directions only help if the user can reach their first step.
4. **Offline is normal.** Show saved content straight away, with a quiet note when it may be old.
5. **Ask late.** Request location and accounts only when a tap needs them.

## What is wrong today

| Problem | Evidence | Change |
| --- | --- | --- |
| Sign-in blocks everything | `/` opens `LoginView` in `lib/config/routes.dart` | Open on search (FR-1) |
| Location is requested on the sign-in screen | `login.dart:45` | Ask from the locate button (FR-14) |
| Users must know the department before searching | `GuidaSearchButton` only receives one department | Search everything (FR-2) |
| A department looks empty until you type | The location list is commented out in `locations.dart` | Show all its places (FR-3) |
| Directions assume you are at the starting point | The sample in `strings.dart` begins "From the SEES cabin" | Name it and link to it (FR-7, FR-8) |
| The map is blank | `map.dart:72` | Offline campus map (FR-13) |
| Failed loads look like empty faculties | `location_data_controller.dart:29` | Saved copy plus a clear message (NFR-9) |
| Text uses screen-scaled sizes | `.sp` from `flutter_screenutil` | System text sizes (NFR-4) |

## Structure

Three top-level sections: a bottom bar on phones, a side rail on wide screens.

```mermaid
flowchart TD
  Find[Find: search, recent, browse] --> Place[Place details]
  Map[Map: campus and places] --> Place
  Saved[Saved places] --> Place
  Find --> Dept[Department places]
  Dept --> Place
  Place --> Start[Walk there on Guida's map]
  Place --> Guide[Step-by-step directions]
  Guide --> Done[Did you find it?]
  Done -->|No| Report[Report a problem]
  Place --> Report
  Find --> Settings[Settings and optional account]
```

## Main flow

1. Open the app. The search field is ready, with recent places below.
2. Type "ELT". Results show the name, building and department.
3. Open the place. Check the photo and the line "Start from SEES cabin".
4. Tap **Start directions**, or **Take me to the start** if not there yet.
5. Follow each step with **Next**.
6. Arrive, then answer "Did you find it?"

First use has no tour or welcome slides. A new install opens on Find with the faculties listed.

## Screens

### Find
- Large search field, recent places, then faculties that expand to departments.
- Results replace the content below the field as the user types.
- **No match:** "No place called 'xyz'. Check the spelling or browse by faculty." with **Tell us what's missing**.

### Department
- All its places, with building and floor. Only departments with places appear.

### Place details
- Name first, then building and floor, photo, routes, and a save button.
- With several routes, the user picks by starting point.
- Primary action: **Start directions**. Secondary: **Take me to the start**, **Show on map**.
- **No directions yet:** show what is known and offer the map and the report form.

### Directions
- One step fills the screen: direction icon, instruction, distance, optional photo.
- **Back** and **Next** sit within thumb reach, with "Step 3 of 8" in words.
- **All steps** opens the full list, where any step can be tapped.
- The screen stays awake here only.
- The final step leads to "Did you find it?" inline, not in a pop-up.

### Map
- Opens on the campus. Tapping a place shows a short card that opens its details.
- The locate button asks for permission, with a one-line reason first.
- **Off campus:** keep the campus in view and say "You're outside the campus map."
- Shows the required OpenStreetMap credit.

### Walk there
- Draws the way from the user's position on Guida's map. No other app opens.
- Says the next turn and the distance left. The way is worked out again as the user moves.
- The line is solid along roads, and dotted where no road is mapped.
- **Off campus:** "You're outside the campus", and it starts once they arrive.
- At the starting point of a written route, it offers **Start directions**.

### Saved
- Saved places, removable with undo.
- **Empty:** "Save the places you visit often to open them quickly." with **Find a place**.

### Settings and account
- Appearance, clear recent places, data date, privacy, and optional sign-in.
- The account screen offers password reset, sign-out and deletion (FR-17, FR-18).

## States every screen must cover

| State | Behaviour |
| --- | --- |
| First launch offline | Built-in copy of the campus data, fully usable |
| Refreshing | Content stays visible; no full-screen spinner |
| Update failed | "Couldn't update. Showing places from 12 December." with **Try again** |
| Photo failed | Space collapses and text remains |
| Permission refused | Explain once, link to phone settings, keep everything else working |
| Saved place removed from campus data | "This place is no longer listed." with **Remove** |

## Phones and tablets

| Width | Layout |
| --- | --- |
| Under 600 | Bottom bar, one column |
| 600 to 839 | Side rail, one column with a readable maximum width |
| 840 and over | Side rail, list and details side by side |

Landscape directions place the photo beside the text. Layout follows available width, not device
type, so split screen works. Back gestures behave as each platform expects.

## Accessibility

- Text follows the phone's size setting, with no fixed-height text containers.
- Direction is always written, never shown only by icon or colour.
- Step changes are announced to screen readers.
- Every place on the map is also reachable from a list.
- Motion is reduced when the phone asks for it.

## Logo and brand colour

- The master artwork is `assets/brand/guida_logo.svg`, with a square version for app icons.
- Logo red `#FF4F39` on white has a contrast of 3.3:1. That suits large text and icons, not body text,
  which needs 4.5:1. The current app red `#D33333` reaches 4.9:1.
- The [design](design.md) pairs the logo red with a darker red, `#C42A14`, for text and buttons.

## Words

Use "place", "directions" and "starting point" throughout. Buttons say what they do. Errors say
what happened and what to do next.

## Test before building everything

Give 5 students, including at least 2 new ones, a clickable prototype and then a real walk:

1. Find a named lecture room and begin its directions.
2. Reach the starting point from somewhere else.
3. Resume after locking the phone halfway.
4. Report a wrong step.

Record completion, time, wrong turns and their words. Do not record names.
