# Contributing to Cozy Farm Android

Thank you for your interest in Cozy Farm Android!

## Development Setup
- Engine: **Godot 4.5.2-stable** (2D-only Android release template for exports; Android 7.0+ / API 24+, `arm64-v8a`).
- Test suite: **GUT** (`addons/gut/` — keep `addons/gut/` unmodified).
- Run the headless test suite locally before opening a PR:
  ```bash
  ./scripts/verify_release.sh --runs 1
  ```

## Pull Request Guidelines
1. Keep changes focused on a single feature or fix.
2. Add or update GUT regression tests in `tests/` for gameplay, economy, save/load, or UI behavior changes.
3. Never commit build artifacts (`build/`), `.godot/` caches, keystores, or `.env` files.
4. Ensure all original assets added under `assets/` are CC0-compatible and documented in `assets/CREDITS.md`.
5. If modifying `site/`, run `python3 scripts/verify_seo_site.py` to verify metadata and link integrity.
