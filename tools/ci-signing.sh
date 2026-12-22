#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lorenz Leslie Espinosa

# On the GitHub runner only: puts the signing certificate from the secrets in a
# keychain of its own and tells build.sh its name. The runner is thrown away
# after the build. Without the secrets the build is signed ad hoc.
set -euo pipefail

if [[ -z "${PAWPAD_SIGNING_P12:-}" || -z "${PAWPAD_SIGNING_PASSWORD:-}" ]]; then
    echo "::notice::No signing certificate yet, so this build is signed ad hoc."
    exit 0
fi

# A secret read from a file can carry the file's last line break.
PASSWORD="${PAWPAD_SIGNING_PASSWORD%$'\n'}"
KEYCHAIN="$RUNNER_TEMP/pawpad.keychain-db"
KEYCHAIN_PASSWORD="$(openssl rand -hex 24)"
CERTIFICATE="$RUNNER_TEMP/pawpad.p12"
trap 'rm -f "$CERTIFICATE"' EXIT

print -rn -- "$PAWPAD_SIGNING_P12" | base64 -d > "$CERTIFICATE"
security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security set-keychain-settings "$KEYCHAIN"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security import "$CERTIFICATE" -k "$KEYCHAIN" -P "$PASSWORD" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN" >/dev/null
security list-keychains -d user -s "$KEYCHAIN" $(security list-keychains -d user | tr -d '"')
echo "PAWPAD_SIGN_IDENTITY=Pawpad Signing" >> "$GITHUB_ENV"
