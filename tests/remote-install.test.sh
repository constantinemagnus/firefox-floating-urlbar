#!/usr/bin/env bash
# Offline test for install-remote.sh: a stubbed curl serves a fixture repo
# archive. Stub installers check forwarding; real installers check downloaded inputs.
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_DIR="$(mktemp -d)"
TEST_DIR="$(cd -- "$TEST_DIR" && pwd -P)"
trap 'rm -rf -- "$TEST_DIR"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

mkdir -p "$TEST_DIR/fixture/firefox-floating-urlbar-main" "$TEST_DIR/bin" "$TEST_DIR/tmp"
cat > "$TEST_DIR/fixture/firefox-floating-urlbar-main/install.sh" <<'INSTALL'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$TEST_INSTALL_TRACE"
exit "${TEST_INSTALL_EXIT:-0}"
INSTALL
cat > "$TEST_DIR/fixture/firefox-floating-urlbar-main/uninstall.sh" <<'UNINSTALL'
#!/usr/bin/env bash
printf '%s\n' uninstall "$@" > "$TEST_INSTALL_TRACE"
exit "${TEST_INSTALL_EXIT:-0}"
UNINSTALL
chmod +x "$TEST_DIR/fixture/firefox-floating-urlbar-main/install.sh"
tar -czf "$TEST_DIR/repo.tar.gz" -C "$TEST_DIR/fixture" firefox-floating-urlbar-main
cat > "$TEST_DIR/bin/curl" <<'CURL'
#!/usr/bin/env bash
set -euo pipefail
if [[ -n "${TEST_CURL_FAIL:-}" ]]; then exit "$TEST_CURL_FAIL"; fi
output="" write_out="" fail=false head=false url="${*: -1}"
while (( $# )); do
    case "$1" in
        --output) output="$2"; shift ;;
        --write-out) write_out="$2"; shift ;;
        --fail) fail=true ;;
        --head) head=true ;;
    esac
    shift
done
release=https://github.com/constantinemagnus/firefox-floating-urlbar/releases
# Like curl: --write-out reports the status even when --fail turns it into exit 22.
respond() {
    if [[ "$1" == 200 ]]; then cp "$2" "$output"; else printf 'HTTP %s page\n' "$1" > "$output"; fi
    if [[ "$write_out" == '%{http_code}' ]]; then printf '%s' "$1"; fi
    if [[ "$1" != 200 && "$fail" == true ]]; then exit 22; fi
}
if [[ "$url" == https://example.invalid/repo.tar.gz ]]; then
    cp "$TEST_FIXTURE_ARCHIVE" "$output"
elif [[ "$url" == https://codeload.github.com/constantinemagnus/firefox-floating-urlbar/tar.gz/refs/heads/main ]]; then
    printf '%s\n' "$url" >> "$TEST_DOWNLOAD_TRACE"
    cp "$TEST_DEFAULT_ARCHIVE" "$output"
elif [[ "$url" == "$release/latest" && "$head" == true && "$write_out" == '%{redirect_url}' ]]; then
    printf '%s\n' "$url" >> "$TEST_DOWNLOAD_TRACE"
    printf '%s' "$TEST_LATEST"
elif [[ "$url" == "$release/download/v9.8.7/firefox-floating-urlbar.tar.gz" ]]; then
    printf '%s\n' "$url" >> "$TEST_DOWNLOAD_TRACE"
    respond "${TEST_ARCHIVE_STATUS:-200}" "$TEST_DEFAULT_ARCHIVE"
elif [[ "$url" == "$release/download/v9.8.7/SHA256SUMS" ]]; then
    printf '%s\n' "$url" >> "$TEST_DOWNLOAD_TRACE"
    if [[ "${TEST_SUMS_STATUS:-200}" == network ]]; then exit 28; fi
    respond "${TEST_SUMS_STATUS:-200}" "$TEST_SUMS"
elif [[ "$url" == https://raw.githubusercontent.com/constantinemagnus/firefox-floating-urlbar/main/install-remote.sh ]]; then
    printf '%s\n' 'printf "downloaded installer ran\n" > "$TEST_INITIAL_TRACE"'
else
    exit 1
fi
CURL
chmod +x "$TEST_DIR/bin/curl"
export PATH="$TEST_DIR/bin:$PATH" TMPDIR="$TEST_DIR/tmp"
export TEST_FIXTURE_ARCHIVE="$TEST_DIR/repo.tar.gz" TEST_INSTALL_TRACE="$TEST_DIR/install.trace"
export FIREFOX_FLOATING_URLBAR_URL='https://example.invalid/repo.tar.gz'

bash "$REPO_DIR/install-remote.sh" --profile '/temporary profile' --firefox-dir '/temporary Firefox'
[[ "$(cat "$TEST_INSTALL_TRACE")" == "$(printf '%s\n' --profile '/temporary profile' --firefox-dir '/temporary Firefox')" ]] ||
    fail 'remote installer did not forward arguments'
[[ -z "$(find "$TEST_DIR/tmp" -mindepth 1)" ]] || fail 'remote installer left temporary files'

bash "$REPO_DIR/install-remote.sh" --uninstall --profile '/temporary profile'
[[ "$(cat "$TEST_INSTALL_TRACE")" == "$(printf '%s\n' uninstall --profile '/temporary profile')" ]] ||
    fail 'remote installer did not route uninstall arguments'
[[ -z "$(find "$TEST_DIR/tmp" -mindepth 1)" ]] || fail 'remote uninstall left temporary files'

if TEST_INSTALL_EXIT=9 bash "$REPO_DIR/install-remote.sh" --uninstall; then
    fail 'remote installer swallowed child failure'
else
    [[ "$?" == 9 ]] || fail 'remote installer changed child failure status'
fi
[[ -z "$(find "$TEST_DIR/tmp" -mindepth 1)" ]] || fail 'failed remote uninstall left temporary files'

# An override archive must contain the selected installer, for either operation.
for installer in install.sh uninstall.sh; do
    mkdir -p "$TEST_DIR/manual/firefox-floating-urlbar-manual"
    printf 'manual archive\n' > "$TEST_DIR/manual/firefox-floating-urlbar-manual/README.md"
    tar -czf "$TEST_DIR/manual.tar.gz" -C "$TEST_DIR/manual" firefox-floating-urlbar-manual
    args=()
    if [[ "$installer" == uninstall.sh ]]; then args=(--uninstall); fi
    if TEST_FIXTURE_ARCHIVE="$TEST_DIR/manual.tar.gz" bash "$REPO_DIR/install-remote.sh" "${args[@]+"${args[@]}"}" > "$TEST_DIR/layout.log" 2>&1; then fail "accepted archive without $installer"; fi
    grep -q 'unexpected repository archive layout' "$TEST_DIR/layout.log" || fail "missing layout diagnostic for $installer"
    [[ -z "$(find "$TEST_DIR/tmp" -mindepth 1)" ]] || fail 'invalid layout left temporary files'
done

# The override wins over --main, which must not reach the installer.
bash "$REPO_DIR/install-remote.sh" --main --profile '/temporary profile'
[[ "$(cat "$TEST_INSTALL_TRACE")" == "$(printf '%s\n' --profile '/temporary profile')" ]] || fail 'override did not win over --main'

unset FIREFOX_FLOATING_URLBAR_URL
export TEST_DEFAULT_ARCHIVE="$TEST_DIR/repo.tar.gz" TEST_DOWNLOAD_TRACE="$TEST_DIR/download.trace" TEST_SUMS="$TEST_DIR/SHA256SUMS"
releases=https://github.com/constantinemagnus/firefox-floating-urlbar/releases
main_archive=https://codeload.github.com/constantinemagnus/firefox-floating-urlbar/tar.gz/refs/heads/main
export TEST_LATEST="$releases/tag/v9.8.7"
sha256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | awk '{ print $1 }'; }
# Same layout as packaging/build-installers.sh: other archives share the file.
write_sums() {
    printf '%s  %s\n' "$(sha256 "$1")" firefox-floating-urlbar.tar.gz \
        "$(printf '%064d' 1)" firefox-floating-urlbar.zip "$(printf '%064d' 2)" firefox-floating-urlbar-manual.zip > "$TEST_SUMS"
}
write_sums "$TEST_DEFAULT_ARCHIVE"
# Runs the installer with the given arguments, then checks what it ran and downloaded.
expect_install() {
    local name="$1" installed="$2" downloaded="$3"
    shift 3
    rm -f "$TEST_INSTALL_TRACE" "$TEST_DOWNLOAD_TRACE"
    bash "$REPO_DIR/install-remote.sh" "$@" > "$TEST_DIR/install.log" 2>&1 || { cat "$TEST_DIR/install.log"; fail "$name failed"; }
    [[ "$(cat "$TEST_INSTALL_TRACE")" == "$installed" ]] || fail "$name forwarded the wrong arguments"
    [[ "$(cat "$TEST_DOWNLOAD_TRACE")" == "$downloaded" ]] || fail "$name downloaded unexpected URLs"
    [[ -z "$(find "$TEST_DIR/tmp" -mindepth 1)" ]] || fail "$name left temporary files"
}
release_urls="$(printf '%s\n' "$releases/latest" "$releases/download/v9.8.7/firefox-floating-urlbar.tar.gz" "$releases/download/v9.8.7/SHA256SUMS")"
uninstall_arguments="$(printf '%s\n' uninstall --profile '/temporary profile')"

# Catches: installing something other than one tagged release, rejecting a valid
# checksum, or losing arguments on the default path.
expect_install 'default release' "$uninstall_arguments" "$release_urls" --uninstall --profile '/temporary profile'
if grep -q Warning "$TEST_DIR/install.log"; then fail 'verified release printed a warning'; fi
# Catches: redirect decorations ending up in the download URLs.
for suffix in '/?from=latest#notes' $'\r'; do
    TEST_LATEST="$releases/tag/v9.8.7$suffix" expect_install 'decorated redirect' "$uninstall_arguments" "$release_urls" --uninstall --profile '/temporary profile'
done
# Catches: macOS, which has only shasum, being unable to verify.
if command -v shasum >/dev/null 2>&1; then
    (
        # shellcheck disable=SC2317,SC2329  # Called by the installer through the exported function.
        command() { if [[ "$*" == '-v sha256sum' ]]; then return 1; fi; builtin command "$@"; }
        export -f command
        expect_install 'shasum fallback' "$uninstall_arguments" "$release_urls" --uninstall --profile '/temporary profile'
    )
fi
# Catches: releases without checksums becoming uninstallable, or skipping silently.
TEST_SUMS_STATUS=404 expect_install 'release without SHA256SUMS' "$uninstall_arguments" "$release_urls" --uninstall --profile '/temporary profile'
grep -q 'Warning: release v9.8.7 has no SHA256SUMS' "$TEST_DIR/install.log" || fail 'missing SHA256SUMS was not reported'

# Catches: --main leaking to the installers, or hiding a --uninstall on either side of it.
expect_install '--main' "$(printf '%s\n' --profile '/temporary profile')" "$main_archive" --main --profile '/temporary profile'
expect_install '--main --uninstall' "$uninstall_arguments" "$main_archive" --main --uninstall --profile '/temporary profile'
expect_install '--uninstall --main' "$uninstall_arguments" "$main_archive" --uninstall --main --profile '/temporary profile'
expect_install 'trailing --main' "$uninstall_arguments" "$main_archive" --uninstall --profile '/temporary profile' --main

# Catches: running an installer that was not found, not downloaded, or not verified.
printf 'not an archive\n' > "$TEST_DIR/corrupt.tar.gz"
printf '%s  firefox-floating-urlbar.zip\n' "$(sha256 "$TEST_DEFAULT_ARCHIVE")" > "$TEST_DIR/sums-missing"
printf 'abc123  firefox-floating-urlbar.tar.gz\n' > "$TEST_DIR/sums-malformed"
expect_failure() {
    local name="$1" message="$2" status=0
    shift 2
    rm -f "$TEST_INSTALL_TRACE"
    bash "$REPO_DIR/install-remote.sh" "$@" > "$TEST_DIR/failure.log" 2>&1 || status=$?
    [[ "$status" != 0 ]] || fail "accepted $name"
    grep -q -- "$message" "$TEST_DIR/failure.log" || { cat "$TEST_DIR/failure.log"; fail "$name gave no useful diagnostic"; }
    [[ ! -e "$TEST_INSTALL_TRACE" ]] || fail "ran installer after $name"
    [[ -z "$(find "$TEST_DIR/tmp" -mindepth 1)" ]] || fail "$name left temporary files"
}
no_release='could not find the latest release'
TEST_CURL_FAIL=7 expect_failure 'unreachable latest release' "$no_release"
TEST_LATEST='' expect_failure 'missing redirect' "$no_release"
TEST_LATEST="$releases" expect_failure 'repository without releases' "$no_release"
TEST_LATEST="$releases/tag/v1/../../evil" expect_failure 'tag with a path' "$no_release"
TEST_LATEST='https://example.invalid/a/b/releases/tag/v9.8.7' expect_failure 'redirect to another host' "$no_release"
TEST_ARCHIVE_STATUS=404 expect_failure 'missing release archive' ''
TEST_DEFAULT_ARCHIVE="$TEST_DIR/corrupt.tar.gz" expect_failure 'checksum mismatch' 'checksum mismatch'
TEST_SUMS="$TEST_DIR/sums-missing" expect_failure 'missing checksum entry' 'no valid entry'
TEST_SUMS="$TEST_DIR/sums-malformed" expect_failure 'malformed checksum entry' 'no valid entry'
TEST_SUMS_STATUS=500 expect_failure 'SHA256SUMS server error' 'HTTP 500'
TEST_SUMS_STATUS=network expect_failure 'SHA256SUMS network error' 'could not download SHA256SUMS'
TEST_CURL_FAIL=7 expect_failure 'unreachable main archive' '' --main
TEST_DEFAULT_ARCHIVE="$TEST_DIR/corrupt.tar.gz" expect_failure 'corrupt main archive' '' --main

# Serve the checkout's real installers through the same archive download path.
export XDG_CONFIG_HOME="$TEST_DIR/config"
real_source="$TEST_DIR/real-source/firefox-floating-urlbar-main"
mkdir -p "$real_source/JS" "$real_source/CSS" "$TEST_DIR/real-profile/chrome/utils" "$TEST_DIR/real-Firefox/defaults/pref"
cp "$REPO_DIR/"*.sh "$REPO_DIR/fx-autoconfig.conf" "$real_source/"
cp "$REPO_DIR/JS/replace-new-tab.uc.js" "$real_source/JS/"
cp "$REPO_DIR/CSS/firefox-floating-urlbar.uc.css" "$real_source/CSS/"
tar -czf "$TEST_DIR/real.tar.gz" -C "$TEST_DIR/real-source" firefox-floating-urlbar-main
export TEST_DEFAULT_ARCHIVE="$TEST_DIR/real.tar.gz"
write_sums "$TEST_DEFAULT_ARCHIVE"
printf '#!/bin/sh\nexit 1\n' > "$TEST_DIR/bin/pgrep"
chmod +x "$TEST_DIR/bin/pgrep"
printf 'initialized profile\n' > "$TEST_DIR/real-profile/prefs.js"
printf 'existing external loader\n' > "$TEST_DIR/real-profile/chrome/utils/boot.sys.mjs"
printf 'existing manifest\n' > "$TEST_DIR/real-profile/chrome/utils/chrome.manifest"
printf '[App]\n' > "$TEST_DIR/real-Firefox/application.ini"
printf '#!/bin/sh\nexit 0\n' > "$TEST_DIR/real-Firefox/firefox"
chmod +x "$TEST_DIR/real-Firefox/firefox"
printf '// existing startup\n' > "$TEST_DIR/real-Firefox/config.js"
printf '// existing preferences\n' > "$TEST_DIR/real-Firefox/defaults/pref/config-prefs.js"
bash "$REPO_DIR/install-remote.sh" --profile "$TEST_DIR/real-profile" --firefox-dir "$TEST_DIR/real-Firefox" > "$TEST_DIR/real-install.log" 2>&1 || {
    cat "$TEST_DIR/real-install.log"; fail 'real downloaded installer failed';
}
cmp "$REPO_DIR/JS/replace-new-tab.uc.js" "$TEST_DIR/real-profile/chrome/JS/replace-new-tab.uc.js" || fail 'real remote install missed JavaScript'
cmp "$REPO_DIR/CSS/firefox-floating-urlbar.uc.css" "$TEST_DIR/real-profile/chrome/CSS/firefox-floating-urlbar.uc.css" || fail 'real remote install missed stylesheet'
[[ -f "$XDG_CONFIG_HOME/firefox-floating-urlbar/profile" ]] || fail 'real remote install missed saved state'
bash "$REPO_DIR/install-remote.sh" --uninstall --profile "$TEST_DIR/real-profile" > "$TEST_DIR/real-uninstall.log" 2>&1 || {
    cat "$TEST_DIR/real-uninstall.log"; fail 'real downloaded uninstaller failed';
}
[[ ! -e "$TEST_DIR/real-profile/chrome/JS/replace-new-tab.uc.js" && ! -e "$TEST_DIR/real-profile/chrome/CSS/firefox-floating-urlbar.uc.css" ]] || fail 'real remote uninstall left payloads'
[[ ! -e "$XDG_CONFIG_HOME/firefox-floating-urlbar/profile" ]] || fail 'real remote uninstall left saved state'
[[ "$(cat "$TEST_DIR/real-profile/chrome/utils/boot.sys.mjs")" == 'existing external loader' ]] || fail 'real remote uninstall changed external loader'
[[ -z "$(find "$TEST_DIR/tmp" -mindepth 1)" ]] || fail 'real remote install/uninstall left temporary downloads'

# Execute the actual README paste command with success and failure from our stub.
paste_command="$(sed -n '/^installer=$(curl /{p;q;}' "$REPO_DIR/README.md")"
[[ -n "$paste_command" ]] || fail 'Bash installation command missing from README'
export TEST_INITIAL_TRACE="$TEST_DIR/initial.trace"
bash -c "$paste_command"
[[ "$(cat "$TEST_INITIAL_TRACE")" == 'downloaded installer ran' ]] || fail 'paste command did not execute the downloaded installer'
rm "$TEST_INITIAL_TRACE"
status=0
TEST_CURL_FAIL=7 bash -c "$paste_command" || status=$?
[[ "$status" == 7 ]] || fail 'paste command swallowed initial download failure'
[[ ! -e "$TEST_INITIAL_TRACE" ]] || fail 'paste command ran installer after download failure'

echo 'Remote installer regressions passed (fixture downloads and stubbed curl; no network).'
