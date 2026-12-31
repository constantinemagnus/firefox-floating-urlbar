# v1.8.0: Customizable bar geometry, release-pinned installers, and faster startup

## Highlights

- **Pre-registered preferences in `about:config`:** All `uc.floatingurlbar.*` preferences are now registered with their defaults on startup, so they appear immediately in `about:config` and work cleanly with Firefox's **Reset** button.
- **Customizable bar geometry via `userChrome.css`:** Added `--floatingurlbar-width`, `--floatingurlbar-top-offset`, and `--floatingurlbar-radius` alongside `--floatingurlbar-dim-opacity` for tweaking the centered bar without editing the mod's stylesheet.
- **Release-pinned one-command installers:** One-command installs now use the latest tagged release instead of the `main` branch, and verify it against `SHA256SUMS` (when present) before running. Pass `--main` (Linux/macOS) or `-Main` (Windows) for the unreleased branch.
- **Graceful version guard:** Added an explicit Firefox 157+ / split-popover compatibility check so unsupported versions and ESR bail out cleanly instead of half-applying layout rules.

## Performance & Cleanup

- **Faster startup:** Removed `// @ignorecache` so Firefox caches the script's compiled bytecode across startups.
- **Lower idle & interaction overhead:** Compact-mode observers and listeners now exist only while compact mode is on. Pointer movement is tracked only when the top toolbar has something to reveal, and never forces a style recalculation.
- Simplified startup, teardown, and stylesheet code.

## Docs & Demos

- Re-recorded both default and compact-mode demos (`assets/demo.webp` reduced from 1.7 MB to 634 KB; `assets/compact-demo.webp` replaces the static screenshot).
- Restructured `README.md` to surface compact mode near the top, fold advanced install/uninstall options, and place the AutoConfig security note ahead of install commands.

## Updating

- **One-command / release installs:** Re-run the installer command from the README.
- **Git checkout:** Run `./update.sh`.

After updating, restart Firefox (or click **Clear startup cache** in `about:support` if Firefox was running during installation). Existing preferences remain unchanged.
