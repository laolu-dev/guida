# Guida 3.0 design

Status: approved 2026-12-18. It gives a look to the approved [user experience](ux.md).
The [prototype](prototype/index.html) is the visual reference. Where they differ, this file wins.

## The idea

The logo is a white road through red, with an arrow showing the way. The app works the same way:
**the route is the logo, moving**. In directions, the road bends to match each step and the arrow
travels along it. Everything else stays plain, so that moment stands out.

## Colour

| Role | Light | Dark | Use |
| --- | --- | --- | --- |
| `brand` | `#FF4F39` | `#D63B26` | Search header and directions background. White shapes and large text only |
| `action` | `#C42A14` | `#FF6B57` | Main buttons, selected options, map pins |
| `onAction` | `#FFFFFF` | `#1C0B08` | Text on `action` |
| `link` | `#B52510` | `#FF8A79` | Text buttons, selected tab |
| `tint` | `#FFE6E1` | `#4A1F18` | Selected tab background |
| `background` | `#FFFFFF` | `#171514` | Page |
| `panel` | `#F1F0EF` | `#242120` | Second buttons, notices |
| `ink` | `#1C1B1A` | `#F6F2F0` | Main text |
| `muted` | `#5C5855` | `#B9B2AE` | Supporting text |
| `line` | `#DAD7D4` | `#3D3836` | Dividers |
| `fieldLine` | `#85807C` | `#8C8480` | Borders of inputs and unselected options |
| `walked` | `#FFB9AE` | `#F08A7A` | Road already covered |

White on `brand` is 3.3:1 in light mode. Never put text under 24 px, or 18.7 px bold, on it.

Map colours: campus `#F4F2EF`, buildings `#CBC5BE`, roads white, water `#BFD9E4`, pitches `#C9DDBD`.
Dark: `#33302D`, `#57504B`, `#6E6660`, `#1D3440`, `#36472F`.

## Type

**Overpass**, one family in 400, 600, 700 and 800. It is drawn from road-sign lettering and is
open source (SIL OFL). It replaces Montserrat. Bundle the files and their licence in the app; do not
download fonts at runtime. Check Yoruba letters with tone marks before adopting it.

| Style | Size / weight | Use |
| --- | --- | --- |
| Display | 38 / 800 | "Where are you going?" |
| Title | 32 / 800 | Place name |
| Instruction | 28 / 700, 38 on tablets | Current step |
| Distance | 24 / 800, 30 on tablets | Distance and turn |
| Section | 21 / 700 | List headings |
| Body | 17 / 400, 600 for names | Rows and text |
| Button | 18 / 700 | Buttons |
| Small | 15 / 400 | Supporting lines |
| Tab | 14 / 600 | Navigation labels |

Sizes are logical pixels and follow the phone's text setting. On tablets the instruction
may grow less than the setting so long words fit, but never below 28 times the text scale. Decoration hides at large sizes.

## Shape, space and motion

- Spacing steps: 4, 8, 12, 16, 20, 24, 32. Page margin 20.
- Corners: 16 for buttons, cards and maps; 14 for notices and inputs; 26 for the directions panel.
- Touch targets at least 48 x 48. Main buttons 56 high, **Next** and **Back** 64.
- Lists use dividers, not cards. Shadows appear only over the map.
- Icons share one 24 px outline style. In Flutter use the matching Material Symbols.
- State changes take 150 to 200 ms. The road moves for 450 to 900 ms, and jumps when the phone asks for
  reduced motion.

## Main components

| Component | States to build |
| --- | --- |
| Search field | Empty, focused (header shrinks), results, no match |
| Place row | Normal, pressed, focused, selected on tablets |
| Button | Filled, soft, text; pressed, focused, disabled |
| Route choice | Selected, not selected |
| Road | Start, each step, all steps open, arrived |
| Bottom bar | Selected, not selected. Slim, tabs centred, 65% transparent with the page blurred behind |
| Map pin | Normal, selected, focused; names appear only where they fit |
| Notice and message | Update failed, saved, removed with undo, report kept for later |

### Road

- It is a sketch drawn from each step's turn and distance, **not a scaled map**.
- Turns: straight 0°, slight 35°, left or right 90°.
- Segment length: `min(230, 105 + metres x 2.4)`; the last segment is 110. Corner radius 42, road width 46.
- The arrow stays still and upright while the road turns beneath it. The destination is a dark dot.
- Screen readers skip it, because the step text says the same thing.
- In Flutter: one `CustomPainter` and one `AnimationController`, with no extra package.

## Layout

| Width | Directions | Everything else |
| --- | --- | --- |
| Under 600 | Road above, text below | Bottom tabs, one column |
| 600 to 839 | Road left, text right | Side tabs, one column |
| 840 and over, at least 500 high | Road left, larger text right | Side tabs, 380 px list, details or map beside it |

## Known limits of the prototype

- Only the SEES cabin route uses existing Guida content. Items marked `sample` in
  [data.js](prototype/data.js) are made up.
- The office and ELT have approximate map positions. The SEES cabin position is unknown.
- Place photos are not shown because none have been supplied. When one exists it sits above the map.
- Sign-in, location, sending reports and the phone's map app are simulated.
- The prototype loads its font from Google Fonts. The app will not.

## View it

From the project folder, run `python3 -m http.server 8765 --bind 127.0.0.1 --directory docs/prototype`
and open `http://localhost:8765`.
