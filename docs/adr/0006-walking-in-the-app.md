# ADR 6: Walking routes inside the app

Status: accepted, 2026-12-19

## Context

Guida sent people to Apple Maps or Google Maps to reach a place. The owner wants navigation to stay
inside the app.

## Decision

- Work out the way on the phone, from the OpenStreetMap roads already built into the app.
- Use only roads inside the campus boundary. Join roads that end within 3 metres of each other,
  because the built-in map is simplified.
- Show the way on Guida's own map, with the next turn and the distance left.
- Remove `url_launcher`, so the app cannot open another app.

## Why

It works offline, needs no key or account, and the position never leaves the phone. The roads reach
every place that has a position.

## Consequences

- Routes follow roads. Only about 1 km of footpaths is mapped, so a known short cut may be missing.
- The last stretch, up to about 80 metres, is a straight dotted line to the middle of a building.
- Nobody has walked the routes to check them, and gates or closed roads are not known.
- Guida no longer helps people travel to the campus.
- Adding footpaths to OpenStreetMap and rebuilding the map improves the routes.

## Alternatives

- **An online routing service:** may know more paths, but needs a connection, sends the position
  away, and usually needs a key.
- **An embedded Google map:** needs a key and billing, and does not work offline.
