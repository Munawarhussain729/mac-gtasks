#!/bin/bash
# Configure, build, sign and install Tasks on this Mac.
# Usage: bash scripts/setup.sh [client_secret.json]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SECRETS="$ROOT/Shared/GoogleAuthSecrets.swift"
DERIVED="$ROOT/build/DerivedData"
INSTALLED="/Applications/Tasks.app"
BUNDLE_ID="com.googletasks.Tasks"

die() { printf '\n%s\n' "$*" >&2; exit 1; }

[[ $EUID -ne 0 ]] || die "Run this without sudo."

xcodebuild -version >/dev/null 2>&1 || die "Install Xcode from the App Store, open it once, then run this again."

# 1. Google client
JSON="${1:-}"
if [[ -z "$JSON" ]] && { [[ ! -f "$SECRETS" ]] || grep -q 'YOUR_CLIENT_ID' "$SECRETS"; }; then
  JSON="$(ls -t "$HOME"/Downloads/client_secret*.json 2>/dev/null | head -1 || true)"
  [[ -n "$JSON" ]] || die "No Google client found. In https://console.cloud.google.com/:
  1. Enable the Google Tasks API.
  2. Create an OAuth client of type 'Desktop app'.
  3. Download its JSON to your Downloads folder.
Then run this again."
fi

if [[ -n "$JSON" ]]; then
  [[ -f "$JSON" ]] || die "File not found: $JSON"
  client_id="$(plutil -extract installed.client_id raw -o - "$JSON" 2>/dev/null)" \
    || die "$JSON is not a 'Desktop app' OAuth client file."
  client_secret="$(plutil -extract installed.client_secret raw -o - "$JSON" 2>/dev/null)" \
    || die "$JSON has no client secret."
  # The values are written into Swift source, so allow only the characters Google uses.
  [[ "$client_id" =~ ^[A-Za-z0-9._-]+$ && "$client_secret" =~ ^[A-Za-z0-9_-]+$ ]] \
    || die "Unexpected characters in $JSON."
  cat > "$SECRETS" <<EOF
import Foundation

enum GoogleAuthSecrets {
    static let clientID = "$client_id"
    static let clientSecret = "$client_secret"
}
EOF
  echo "Google client saved from $JSON"
fi

# 2. Signing team
TEAM="${TEAM:-$(security find-certificate -c "Apple Development" -p 2>/dev/null \
  | openssl x509 -noout -subject -nameopt multiline 2>/dev/null \
  | awk -F'= ' '/organizationalUnitName/ {print $2; exit}' || true)}"
[[ -n "$TEAM" ]] || die "No signing certificate found. In Xcode:
  1. Settings > Accounts: add your Apple ID.
  2. Select it, choose Manage Certificates, then + > Apple Development.
Then run this again."

# 3. Build
echo "Building for team $TEAM (this can take a few minutes)..."
mkdir -p "$ROOT/build"
LOG="$ROOT/build/setup.log"
xcodebuild -project "$ROOT/Tasks.xcodeproj" -scheme Tasks -configuration Release \
  -destination 'platform=macOS' -derivedDataPath "$DERIVED" \
  -allowProvisioningUpdates DEVELOPMENT_TEAM="$TEAM" build >"$LOG" 2>&1 \
  || { grep -E 'error:' "$LOG" | sort -u | head -10 >&2; die "Build failed. Full log: $LOG"; }

# 4. Install
if [[ -d "$INSTALLED" ]]; then
  existing="$(defaults read "$INSTALLED/Contents/Info" CFBundleIdentifier 2>/dev/null || true)"
  [[ "$existing" == "$BUNDLE_ID" ]] || die "A different app is already at $INSTALLED. Move it, then run this again."
  rm -rf "$INSTALLED"
fi
ditto "$DERIVED/Build/Products/Release/Tasks.app" "$INSTALLED"
open "$INSTALLED"

cat <<'EOF'

Installed. Two things left:
  1. Sign in with Google in the app that just opened.
  2. Control-click the desktop > Edit Widgets > Tasks, then set the list to "Today".
EOF
