# Guida 3.0 requirements

Status: approved 2026-12-18. Baseline: commit `e1a19c8` plus uncommitted changes.

Related: [user experience](ux.md), [design](design.md),
[architecture](architecture.md), [decisions](adr/).

## Purpose

Someone who does not know the UNILAG campus needs to reach a specific room or office on time.
General map apps can get them near a building. Guida covers the last part: which entrance, which
stairs, which door.

**Core promise:** find a place by name and follow clear steps to its door, even without data.

## Users

These are assumptions drawn from the existing app. No user research was found in the repo, so
check them with students before launch.

| User | Situation | Needs |
| --- | --- | --- |
| New student | Late for a lecture, outdoors, one hand free, patchy data | Fast search, short steps, photos |
| Visitor | First time on campus, may never return | No account, plain names, a starting point they can find |
| Returning student | Knows the campus, not this office | Search, saved and recent places |
| Maintainer | Keeps directions correct | A checked way to edit and publish |

## Scope

- **3.0:** every requirement marked Must, then Should if it does not delay release.
- **Later:** worthwhile, but it needs data or evidence that does not exist yet.

## Functional requirements

### Find a place

| ID | Priority | Requirement | Accepted when |
| --- | --- | --- | --- |
| FR-1 | Must | Use search, browse, directions and the map without an account | A fresh install reaches a place's directions with no sign-in screen |
| FR-2 | Must | Search all places at once by name, other names, department or building | "ELT" and the full name find the same place, and one mistyped letter still matches |
| FR-3 | Must | Browse by faculty, then department, then place | Every published place is reachable, and empty departments are not shown |
| FR-4 | Must | Show recent places on the first screen | The last 10 opened places survive a restart and can be cleared |
| FR-5 | Must | Save and unsave places on the device | Saved places survive a restart and open offline |

### Get there

| ID | Priority | Requirement | Accepted when |
| --- | --- | --- | --- |
| FR-6 | Must | Show a place's name, building, floor, photo and available routes | Missing details are left out, with no blank or broken areas |
| FR-7 | Must | Name the starting point of every route | The user sees "Start from ..." before the first step |
| FR-8 | Must | Lead the user to a place or a starting point inside Guida | The way is drawn on Guida's map, offline, and no other app opens |
| FR-9 | Must | Follow one step at a time, with the option to see all steps | Next, back and jump work, and leaving and returning keeps the step |
| FR-10 | Should | Show a photo for a step when one exists | A failed photo never blocks the step text |
| FR-11 | Must | Ask "Did you find it?" at the end | Yes or no is recorded, and no opens the problem report |
| FR-12 | Must | Report wrong or missing directions | A report made offline is sent once the phone reconnects |

### Map

| ID | Priority | Requirement | Accepted when |
| --- | --- | --- | --- |
| FR-13 | Must | Show campus buildings and places on a map | The campus map opens in flight mode on a fresh install |
| FR-14 | Must | Show the user's position on request | Permission is asked only after tapping the locate button |
| FR-15 | Must | Keep the map useful without location permission | Refusing permission leaves map, search and directions working |
| FR-16 | Must | Draw a walking route from the user's position | Follows mapped campus roads, see [ADR 6](adr/0006-walking-in-the-app.md) |

### Accounts

| ID | Priority | Requirement | Accepted when |
| --- | --- | --- | --- |
| FR-17 | Should | Offer sign-in only to sync saved places between phones | Local saved places merge on first sign-in, with none lost |
| FR-18 | Must, with FR-17 | Reset password, sign out and delete the account in the app | Deleting removes the account and its saved places |

### Content

| ID | Priority | Requirement | Accepted when |
| --- | --- | --- | --- |
| FR-19 | Must | Serve all content without Google Sheets or Drive | No Sheets, Apps Script or Drive address remains in the app |
| FR-20 | Must | Update places without an app release | A published change appears on the next online launch |
| FR-21 | Must | Validate content before publishing | Missing names, empty steps and duplicate IDs stop the publish |
| FR-22 | Later | Let non-developers edit content in an admin screen | Wait until someone other than the developer maintains content |

## Quality requirements

Targets are proposals to confirm on real devices. None has been measured.

| ID | Requirement | Target |
| --- | --- | --- |
| NFR-1 | Offline | Search, browse, directions and the map work in flight mode on first launch |
| NFR-2 | Speed | Usable first screen within 2 seconds on a mid-range Android phone |
| NFR-3 | Search | Results within 100 ms of a keystroke |
| NFR-4 | Accessibility | WCAG 2.1 AA, usable at 200% text size, works with TalkBack and VoiceOver |
| NFR-5 | Touch | Targets of at least 48 x 48 |
| NFR-6 | Privacy | The user's position never leaves the phone, and no background location |
| NFR-7 | Security | No paid API key in the app, and clients cannot write campus content |
| NFR-8 | Devices | iOS and Android phones and tablets, portrait and landscape, light and dark |
| NFR-9 | Reliability | Failures show what happened and what to do, never a blank or red screen |
| NFR-10 | Maintainability | Format, analysis and tests pass on every pull request |

## Not in 3.0

- Spoken turn-by-turn navigation, because GPS is unreliable indoors.
- Timetables, chat, events and driving directions.
- Web and desktop versions.

## Success measures

| Measure | Source | Initial target |
| --- | --- | --- |
| People who answer "Yes, I found it" | FR-11 | 80% |
| Time from opening to the first step | Test with 5 students | Under 30 seconds |
| Reports of wrong directions fixed | FR-12 | Within 7 days |

## Open content questions

1. How many places exist today, and how many have complete directions? The live sheet has not been reviewed.
2. Who may approve changes to directions?
3. Are photos free of identifiable people and cleared for use?
