# 5. Build the look around the logo's road

Status: accepted, 2026-12-18

## Context

The current app uses generic forms and cards, and its red differs from the logo. The main use is
reading one instruction at a glance in bright sun.

## Decision

Use the logo's road and arrow as the directions screen, on the logo red. Keep every other screen plain,
with a darker red for buttons and text. Use Overpass for all text. See [design](../design.md).

## Alternatives

- **Standard Material look:** quickest, but it has no link to the logo.
- **Map-led directions:** familiar, but it implies accurate indoor paths that the data does not have.
- **Photo-led directions:** useful, but photos do not exist for most steps. They can be added later.

## Consequences

- Steps need a turn and a distance as separate fields, not one block of text.
- The road must be labelled and described as a sketch, never as a scaled map.
- The road needs its own drawing code and tests.
