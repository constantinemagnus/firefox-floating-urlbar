# Firefox Floating URL Bar

A Zen-style centered URL bar for Firefox, with an optional compact vertical-tab mode. Shipped as a single [fx-autoconfig](https://github.com/MrOtherGuy/fx-autoconfig) script and stylesheet—no extension or full browser theme required.

- **Ctrl+T** floats the URL bar and opens the result in a new tab.
- **Ctrl+L** floats the URL bar to navigate in the current tab.
- **Ctrl+K** floats centered search in the current tab.
- **Compact mode** (optional) moves the address field, toolbar buttons, and pinned extensions above Firefox's vertical tabs.

<p align="center">
  <img src="assets/demo.webp" alt="Floating URL bar demo" width="800">
</p>

## Compact mode

Enable `uc.floatingurlbar.compact` in `about:config`, turn on **expanded vertical tabs** (left or right), and disable Firefox's sidebar **expand on hover** setting.

<p align="center">
  <img src="assets/compact-demo.webp" alt="Compact mode demo: the address field and toolbar buttons sit above vertical tabs, and Ctrl+T and Ctrl+L open the centered URL bar" width="800">
</p>

See [compact mode details](#compact-mode-details) for toolbar, pinned-tab, and fallback behavior.

## Shortcuts

On macOS, use **Cmd** instead of **Ctrl**. Firefox's native suggestion, search-engine, and shortcut settings are preserved.

| Action | Behavior |
| --- | --- |
| `Ctrl+T` | Open centered URL bar; `Enter` opens in a new tab (reuses an empty tab) |
| `Ctrl+L` | Open centered URL bar; `Enter` navigates in the current tab |
| `Ctrl+K` | Open centered search in the current tab (a separate search bar stays native outside compact mode) |
| `Esc` / click away | Cancel editing and restore the current page URL |
| Click address field | Native editing (or centered current-tab bar when `uc.floatingurlbar.float-on-click` is `true`) |
| `F6` / `Alt+D` | Native Firefox focus behavior |
| `+`, File → New Tab, `Ctrl+N` / `Cmd+N` | Native new tab or window |

## Requirements

- **Firefox 157+** (relies on CSS anchor positioning and Firefox's split-popover URL bar; older builds and ESR are unsupported).
- **[fx-autoconfig](https://github.com/MrOtherGuy/fx-autoconfig)** (installed automatically for standard Firefox installs; existing loaders are reused).
- **Sandboxed packages (Flatpak, Snap, Microsoft Store / `WindowsApps`):** These keep Firefox's program directory read-only, so first-time AutoConfig setup isn't automatic. Set up AutoConfig separately first, then run the installer.

> **Security note:** `fx-autoconfig` scripts run with full browser privileges, and first-time setup disables Firefox's AutoConfig sandbox (`general.config.sandbox_enabled=false`) for **all profiles using that Firefox installation**. Review the files—or install from a local clone/release archive—before running.

## Install

Run installers as your normal user (`sudo` / UAC is requested only if shared Firefox startup files need to be written). One-command installs fetch the latest tagged archive from [GitHub Releases](https://github.com/constantinemagnus/firefox-floating-urlbar/releases) over HTTPS and verify it against `SHA256SUMS` (when present) before running.

### Linux / macOS

```bash
installer=$(curl -fsSL https://raw.githubusercontent.com/constantinemagnus/firefox-floating-urlbar/main/install-remote.sh) && bash -c "$installer"
```

### Windows

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm -ErrorAction Stop https://raw.githubusercontent.com/constantinemagnus/firefox-floating-urlbar/main/install-remote.ps1)))"
```

Restart Firefox after installing. If Firefox was open during install and changes don't appear immediately, open `about:support`, click **Clear startup cache**, and restart.

<details>
<summary><strong>Local install, options, <code>--main</code> branch, Arch package, and manual setup</strong></summary>

#### Install from a local clone or release archive

```bash
# Linux / macOS
git clone https://github.com/constantinemagnus/firefox-floating-urlbar.git
cd firefox-floating-urlbar
./install.sh
```

```powershell
# Windows (from a checkout or extracted release ZIP)
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

#### Install the unreleased `main` branch

```bash
# Linux / macOS
installer=$(curl -fsSL https://raw.githubusercontent.com/constantinemagnus/firefox-floating-urlbar/main/install-remote.sh) && bash -c "$installer" -- --main
```

```powershell
# Windows
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm -ErrorAction Stop https://raw.githubusercontent.com/constantinemagnus/firefox-floating-urlbar/main/install-remote.ps1))) -Main"
```

#### Installer flags

| Purpose | Linux / macOS (`install.sh` / remote) | Windows (`install.ps1` / remote) |
| --- | --- | --- |
| Target specific profile (skip prompt) | `--profile DIR` | `-ProfilePath 'C:\path\to\profile'` |
| Firefox install directory | `--firefox-dir DIR` *(macOS: `/Applications/Firefox.app/Contents/Resources`)* | `-FirefoxDirectory 'C:\Program Files\Mozilla Firefox'` |
| Folder containing `profiles.ini` | `--root DIR` | `-Root 'C:\path\to\profiles-root'` |

#### Arch Linux (package-managed AutoConfig)

Build the [local `fx-autoconfig` package](packaging/fx-autoconfig/README.md) first, then run `./install.sh`.

#### Manual install

Install [fx-autoconfig](https://github.com/MrOtherGuy/fx-autoconfig) first, then:

1. Open `about:support` and open your **Profile Folder** / **Profile Directory**.
2. Copy `JS/replace-new-tab.uc.js` → `chrome/JS/` and `CSS/firefox-floating-urlbar.uc.css` → `chrome/CSS/`.
3. In `about:support`, click **Clear startup cache** and restart Firefox.

</details>

## Configuration

Open `about:config` and search for `uc.floatingurlbar`. All preferences are pre-registered with their defaults on startup (Firefox 157+), so you can toggle them directly and use Firefox's **Reset** button without losing existing settings.

| Preference | Default | Effect |
| --- | --- | --- |
| `uc.floatingurlbar.enabled` | `true` | Master switch for the script and stylesheet |
| `uc.floatingurlbar.float-on-click` | `false` | Float the URL bar when clicking the address field (navigates in the current tab) |
| `uc.floatingurlbar.dim` | `true` | Dim the page behind the floating URL bar |
| `uc.floatingurlbar.glass` | `false` | Experimental translucent appearance |
| `uc.floatingurlbar.compact` | `false` | Move the address field and toolbar buttons above vertical tabs |
| `uc.floatingurlbar.compact.hover-reveal` | `true` | Hover the top edge in compact mode to reveal any remaining top-toolbar items (`false` for click-only; `F10`/`Alt` still work) |
| `uc.floatingurlbar.compact.pins.manual` | `false` | Restore Firefox's native pinned-tab height and resize handle in compact mode |
| `uc.floatingurlbar.debug` | `false` | Log events and hook state to the Browser Console (`Ctrl+Shift+J`) |

### Appearance tweaks

Override the centered bar's dimensions, corner radius, or backdrop dimming in your profile's `chrome/userChrome.css` (requires `toolkit.legacyUserProfileCustomizations.stylesheets = true` in `about:config`, followed by **Clear startup cache** and a restart):

```css
:root {
  --floatingurlbar-dim-opacity: 0.35 !important;
  --floatingurlbar-width: clamp(360px, 44vw, 860px) !important;
  --floatingurlbar-top-offset: 20vh !important;
  --floatingurlbar-radius: var(--urlbarview-border-radius, var(--toolbarbutton-border-radius)) !important;
}
```

| Variable | Default | Effect |
| --- | --- | --- |
| `--floatingurlbar-dim-opacity` | `0.35` | Backdrop dim opacity (`0` disables dimming, `1` is opaque black) |
| `--floatingurlbar-width` | `clamp(360px, 44vw, 860px)` | Centered URL bar width (always capped at `calc(100vw - 32px)` on narrow windows) |
| `--floatingurlbar-top-offset` | `20vh` | Distance from the top of the window (very small values may overlap notification bars) |
| `--floatingurlbar-radius` | Firefox's native URL-bar radius | Corner radius for the centered URL bar only (leaves the resting toolbar and sidebar field unchanged) |

### Glass appearance

Set `uc.floatingurlbar.glass = true`:

<p align="center">
  <img src="assets/glass_look.png" alt="Floating URL bar with glass appearance" width="800">
</p>

### Compact mode details

- **Sidebar header:** Visible toolbar buttons, pinned extensions, and the overflow (`»`) menu move above vertical tabs automatically. Reorder or remove buttons with **Customize Toolbar**; wide widgets (like zoom or edit controls) stay on the revealed top toolbar.
- **Address field & site controls:** Click the sidebar field to expand it and navigate in the current tab (or float it centered with `uc.floatingurlbar.float-on-click`). Search engines, site info, permissions, and sharing controls remain accessible in the centered bar.
- **Top toolbar:** Disabled, with no hover trigger, when nothing remains on it. If you keep bookmarks on the Bookmarks Toolbar, wide widgets, or top window controls (macOS or narrow sidebars), hover or click the top edge to reveal it (`uc.floatingurlbar.compact.hover-reveal = false` switches to click-only).
- **Window dragging & menubar:** Drag empty header, toolbar, or vertical-tab space to move the window; press `F10` or `Alt` on Windows/Linux for the native menubar.
- **Pinned tabs & fallbacks:** Pinned-tab rows size to their contents automatically (`uc.floatingurlbar.compact.pins.manual = true` restores Firefox's resize handle). Collapsed sidebars, horizontal tabs, fullscreen, and **Customize Toolbar** fall back to Firefox's standard layout automatically.

## Update & Uninstall

### Update

- **One-command / release installs:** Re-run the installer command above.
- **Git checkout:** Run `./update.sh` (previews incoming commits and changed files before applying, and refuses to overwrite local edits; supports `--choose` and `--yes`).

### Uninstall

Removes only this project's script and stylesheet by default, saving a timestamped backup if you modified them.

```bash
# Linux / macOS (local checkout)
./uninstall.sh

# Linux / macOS (one-command)
installer=$(curl -fsSL https://raw.githubusercontent.com/constantinemagnus/firefox-floating-urlbar/main/install-remote.sh) && bash -c "$installer" -- --uninstall
```

```powershell
# Windows (local checkout)
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall

# Windows (one-command)
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm -ErrorAction Stop https://raw.githubusercontent.com/constantinemagnus/firefox-floating-urlbar/main/install-remote.ps1))) -Uninstall"
```

<details>
<summary><strong>Also remove <code>fx-autoconfig</code> files installed by this project</strong></summary>

Append either flag to the local or one-command uninstaller. Cleanup only deletes files created by this project and stops if other scripts or styles still need the loader. Removing shared startup files disables AutoConfig for **all profiles using that Firefox installation**.

| Cleanup | Bash | PowerShell |
| --- | --- | --- |
| Remove profile loader too | `--remove-autoconfig` | `-RemoveAutoconfig` |
| Remove shared startup files too | `--remove-shared-autoconfig --firefox-dir DIR` | `-RemoveSharedAutoconfig -FirefoxDirectory DIR` |

</details>

## Troubleshooting

- **Nothing changed after installing:** Open `about:support`, click **Clear startup cache**, and restart Firefox.
- **`Ctrl+T` opens a normal tab, or navigation hits the wrong tab:** Set `uc.floatingurlbar.debug = true`, restart Firefox, and check the Browser Console (`Ctrl+Shift+J`).
- **Bar is misaligned or not centered:** Disable conflicting URL-bar/toolbar CSS or scripts, and verify you're running Firefox 157+.
- **"Another AutoConfig configuration exists" (LibreWolf and similar forks):** The installer won't overwrite a foreign AutoConfig. Follow [fx-autoconfig's instructions](https://github.com/MrOtherGuy/fx-autoconfig) to integrate the loader, then rerun the installer with `--profile` (`-ProfilePath` on Windows).
- **Flatpak, Snap, or Microsoft Store Firefox:** Install AutoConfig separately (or use a regular Firefox package), then rerun the installer.

When opening a bug report, include your OS, Firefox version, enabled `uc.floatingurlbar.*` preferences, and any Browser Console output.

## Development

```bash
node --check JS/replace-new-tab.uc.js
shellcheck -x install.sh update.sh uninstall.sh lib.sh autoconfig.sh install-remote.sh packaging/build-installers.sh
bash tests/run.sh
pwsh -NoProfile -File tests/powershell.test.ps1
bash tests/macos.test.sh  # native macOS only
```

CI runs on Linux, Windows (PowerShell 5.1 and 7), and macOS (`x86_64` and `arm64`). Because the JS test suite mocks Firefox internals, visual layout, native keyboard/IME behavior, window dragging, and OS elevation prompts still require manual testing in Firefox.

## License & Attribution

Project code and documentation are licensed under the [MIT License](LICENSE).

- New-tab replacement originally adapted from [Natsumi Browser](https://github.com/greeeen-dev/natsumi-browser) (MIT).
- Centered URL bar and backdrop dimming CSS adapted from [FlexFox](https://github.com/yuuqilin/FlexFox) (MIT).
- [fx-autoconfig](https://github.com/MrOtherGuy/fx-autoconfig) by MrOtherGuy is licensed under MPL-2.0. See [ATTRIBUTION.md](ATTRIBUTION.md) for full notices.

Third-party imagery, website content, logos, and trademarks shown in demo captures retain their respective rights and are not covered by this project's MIT license.
