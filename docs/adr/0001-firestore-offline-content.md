# ADR 1: Firestore content with a built-in offline copy

Status: accepted, 2026-12-18

## Context

Places come from a Google Apps Script backed by a sheet, and photos come from Google Drive. There
is no saved copy, and the owner wants to stop relying on Drive.

## Decision

- Keep source content in `content/`, publish it to Firestore, and ship a copy inside the app.
- Store one document per department, with a version document checked first.
- Ship photos inside the app at first. Move them to Firebase Storage if app size or photo updates
  become a problem.

## Why

Firebase is already set up. The free quota is 50,000 document reads a day, and an unchanged
catalogue costs one read per check. Storage now requires the pay-as-you-go plan, so starting with
built-in photos avoids needing a payment card.

## Consequences

- New photos need an app release until Storage is enabled. Text does not.
- Editing needs a pull request until an admin screen exists.

## Alternatives

- **Content only inside the app:** simplest, but every correction needs a store release.
- **Supabase or a custom server:** capable, but adds another service for no current need.
- **Storage from day one:** better photo updates, but needs billing enabled.

Sources checked 2026-12-15: [Firestore quotas](https://firebase.google.com/docs/firestore/quotas),
[Storage billing changes](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024).
