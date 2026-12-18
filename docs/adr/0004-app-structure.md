# ADR 4: Riverpod, go_router and feature folders

Status: accepted, 2026-12-18

## Context

Code is grouped by type, widgets hold business rules, and shared code imports from screens. The
app already uses Riverpod 3.

## Decision

- Keep Riverpod, with notifiers as view models and repositories injected through providers.
- Use `go_router` for tabs, links to places and system back behaviour.
- Group screens by feature, with shared `domain` and `data` layers.
- Write model parsing by hand with Dart patterns, without code generation.
- Use system text sizes and width breakpoints instead of `flutter_screenutil`.

## Why

Keeping Riverpod avoids a rewrite with no user benefit. The models are few and small, so removing
code generation makes builds simpler.

## Alternatives

- **ChangeNotifier view models:** Flutter's usual example, but it would replace working Riverpod code.
- **Bloc:** solid, but adds migration work without solving a current problem.
