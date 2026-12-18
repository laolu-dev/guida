# ADR 3: No sign-in required

Status: accepted, 2026-12-18

## Context

The app opens on a sign-in screen, yet no feature uses the account. It is a barrier for visitors
and for anyone in a hurry.

## Decision

Open directly on search. Offer an account only for syncing saved places between phones. Make campus
content public to read, protected from client writes.

## Consequences

- The "Remember me" bypass and its start-screen setting disappear.
- This replaces the earlier suggestion to limit campus data to signed-in users.
- An app that creates accounts must also let people delete them. Check current Apple and Google
  rules before release.
- If sync is not wanted, accounts can be removed entirely, which is simpler still.

## Alternatives

- **Keep sign-in mandatory:** gives a user count, but blocks the main task.
- **Remove accounts now:** simplest, but existing users would lose their accounts without notice.
