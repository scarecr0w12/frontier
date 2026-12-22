# Changelog

Record changes to Frontier here, newest first. Categorize Unreleased entries by impact. At release time, move them into a dated `[MAJOR.MINOR.PATCH]` section and tag the corresponding commit as `vMAJOR.MINOR.PATCH`.

## [Unreleased]

### Added

- Start a local game and database from a clean checkout with `./dev/start.sh`. First startup initializes the schema and creates a local administrator with a generated password.
- Document the repository's commit and release workflow for future changes.

### Fixed

- Sign-in and internal links in an authenticated Codex preview stay on the configured HTTPS preview address when the gateway forwards its own hostname.
- The Administration link opens the admin password prompt and dashboard in a new development environment. The PHP image now includes both MySQL drivers the game uses.

History before this changelog is recorded in [Git commits](https://github.com/scarecr0w12/frontier/commits/d6dd1482b7b9eaece4b5edaa2ec00975ff200226/).
