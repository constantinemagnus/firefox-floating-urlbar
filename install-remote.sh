#!/usr/bin/env bash
# One-command installer for Linux and macOS (no Git checkout needed).
# Paste this; it downloads the latest release, checks it against SHA256SUMS,
# runs install.sh, and cleans up:
#
#   installer=$(curl -fsSL https://raw.githubusercontent.com/constantinemagnus/firefox-floating-urlbar/main/install-remote.sh) && bash -c "$installer"
#
# --main installs the unreleased main branch instead. A leading --uninstall runs
# uninstall.sh; other arguments pass through.
# Override the archive with FIREFOX_FLOATING_URLBAR_URL (mostly useful for tests).
set -euo pipefail

die() { echo "Error: $*" >&2; exit 1; }

# Drop --main wherever it appears; the installers do not know it.
use_main=false
for argument in "$@"; do
    shift
    if [[ "$argument" == --main ]]; then use_main=true; else set -- "$@" "$argument"; fi
done

installer=install.sh
if [[ "${1:-}" == --uninstall ]]; then
    installer=uninstall.sh
    shift
fi

command -v curl >/dev/null 2>&1 || die "curl is required."
command -v tar >/dev/null 2>&1 || die "tar is required."

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

repository=https://github.com/constantinemagnus/firefox-floating-urlbar

request() {
    curl --silent --show-error --proto '=https' --tlsv1.2 --connect-timeout 20 "$@"
}

download() {
    request --fail --location --max-time 180 "$@"
}

# Follows the website's redirect, which has no GitHub API rate limit. Without any
# release it leads to /releases, which does not match.
latest_release_tag() {
    local location pattern='^https://github\.com/[^/]+/[^/]+/releases/tag/([A-Za-z0-9._-]+)/?([?#].*)?$'
    location="$(request --fail --head --max-time 60 --output /dev/null \
        --write-out '%{redirect_url}' "$repository/releases/latest")" || return 1
    [[ "${location%$'\r'}" =~ $pattern ]] || return 1
    printf '%s\n' "${BASH_REMATCH[1]}"
}

sha256() {
    if command -v sha256sum >/dev/null 2>&1; then sha256sum < "$1" | awk '{ print $1 }';
    elif command -v shasum >/dev/null 2>&1; then shasum -a 256 < "$1" | awk '{ print $1 }';
    else echo "Error: a SHA-256 tool is required (sha256sum or shasum)." >&2; return 1; fi
}

# Only a missing SHA256SUMS (404) may skip verification; any other failure stops.
verify_release() {
    local tag="$1" asset="$2" archive="$3" status expected actual
    status="$(request --location --max-time 180 --output "$work/SHA256SUMS" --write-out '%{http_code}' \
        "$repository/releases/download/$tag/SHA256SUMS")" || die "could not download SHA256SUMS for $tag."
    case "$status" in
        200) ;;
        404) echo "Warning: release $tag has no SHA256SUMS; continuing without checksum verification." >&2; return ;;
        *) die "could not download SHA256SUMS for $tag (HTTP $status)." ;;
    esac
    # Two entries for one file print two lines, which the pattern rejects.
    expected="$(awk -v asset="$asset" '{ sub(/\r$/, "") } $2 == asset || $2 == "*" asset { print tolower($1) }' "$work/SHA256SUMS")"
    [[ "$expected" =~ ^[0-9a-f]{64}$ ]] || die "SHA256SUMS for $tag has no valid entry for $asset."
    actual="$(sha256 "$archive")" || exit 1
    [[ "$actual" == "$expected" ]] || die "checksum mismatch for $asset from $tag."
}

# Each source is one archive, so every file comes from the same commit.
archive="$work/repo.tar.gz"
if [[ -n "${FIREFOX_FLOATING_URLBAR_URL:-}" ]]; then
    echo "Downloading installer files..."
    download --output "$archive" "$FIREFOX_FLOATING_URLBAR_URL"
elif [[ "$use_main" == true ]]; then
    echo "Downloading installer files (main branch)..."
    download --output "$archive" https://codeload.github.com/constantinemagnus/firefox-floating-urlbar/tar.gz/refs/heads/main
else
    tag="$(latest_release_tag)" || die "could not find the latest release. Try again, or pass --main to use the main branch."
    echo "Downloading installer files ($tag)..."
    download --output "$archive" "$repository/releases/download/$tag/firefox-floating-urlbar.tar.gz"
    verify_release "$tag" firefox-floating-urlbar.tar.gz "$archive"
fi

tar -xzf "$archive" -C "$work"
roots=( "$work"/firefox-floating-urlbar* )
[[ -d "${roots[0]}" && -f "${roots[0]}/$installer" ]] || die "unexpected repository archive layout."
root="${roots[0]}"

# No exec here: replacing the shell would skip the EXIT trap and leak $work.
bash "$root/$installer" "$@"
