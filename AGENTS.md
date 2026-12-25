# Playbox

An ad-free, offline-first iPad play app for a 3-year-old, built with Flutter and Flame.

## Tech Stack

- **Flutter** (managed via FVM, pinned in `.fvmrc`)
- **Flame** for the 2D interactive play canvas
- **Flutter widgets** for the Home Hub shell and Parent Corner

## Commits & releases

- All commits must use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/): `<type>[optional scope]: <description>`, e.g. `feat(bug-garden): add bomb power-up`, `fix(color-sort): …`, `ci: …`. Use `!` or a `BREAKING CHANGE:` footer for breaking changes (major bump). See `docs/conventional-commits.md` for the type/scope rules and examples.
- Releases are automated by release-please (`.github/workflows/release-please.yml`, `release-type: dart`) on pushes to `main`: it opens a Release PR that bumps `pubspec.yaml` (semver + `+build`) and generates `CHANGELOG.md`. Merging that PR creates the `vX.Y.Z` tag and GitHub Release.
- Never bump `version:` in `pubspec.yaml`, edit `CHANGELOG.md`, or create version tags by hand — release-please owns all three.

## Agent skills

### Issue tracker

Issues and specs are tracked as GitHub Issues in `andyhorn/playbox` (via `gh`). See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.
