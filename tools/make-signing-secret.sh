#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lorenz Leslie Espinosa

# Makes Pawpad's own free signing certificate and gives it to GitHub Actions
# as two secrets. Run it once, on a Mac where `gh` is signed in.
#
# With the same certificate on every build, macOS keeps the permission you gave
# Pawpad. It is not an Apple certificate: visitors still click Open Anyway.
#
# It never touches your keychain. A copy stays in ~/.pawpad-signing, readable
# only by you: keep it, because a new certificate would ask everyone for the
# permission again.
set -euo pipefail

REPO=lorenzespinosa/pawpad
NAME="Pawpad Signing"
KEEP="$HOME/.pawpad-signing"

command -v gh >/dev/null || { echo "This needs the GitHub CLI: brew install gh" >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "Sign in first: gh auth login" >&2; exit 1; }

umask 077
if [[ ! -f "$KEEP/pawpad.p12" ]]; then
    mkdir -p "$KEEP"
    WORK="$(mktemp -d)"
    trap 'rm -rf "$WORK"' EXIT
    openssl rand -hex 24 > "$KEEP/password"
    openssl req -x509 -newkey rsa:2048 -nodes -days 7300 -subj "/CN=$NAME" \
        -keyout "$WORK/key.pem" -out "$WORK/cert.pem" \
        -addext "keyUsage=critical,digitalSignature" \
        -addext "extendedKeyUsage=critical,codeSigning" \
        -addext "basicConstraints=critical,CA:false" 2>/dev/null
    # The older algorithms are the ones macOS imports reliably.
    openssl pkcs12 -export -name "$NAME" -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
        -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1 \
        -passout "file:$KEEP/password" -out "$WORK/pawpad.p12"
    mv "$WORK/pawpad.p12" "$KEEP/pawpad.p12"
    echo "Made the certificate."
else
    echo "Using the certificate you already have."
fi

base64 < "$KEEP/pawpad.p12" | gh secret set PAWPAD_SIGNING_P12 --repo "$REPO"
gh secret set PAWPAD_SIGNING_PASSWORD --repo "$REPO" < "$KEEP/password"
echo "Done. The next build is signed with it."
