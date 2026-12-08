#!/usr/bin/env bash
set -euo pipefail

echo "=== MASHWAR Production Vercel Build ==="

FLUTTER_DIR="${VERCEL_FLUTTER_DIR:-/tmp/flutter}"

if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
  echo "==> Installing Flutter stable SDK into $FLUTTER_DIR ..."
  rm -rf "$FLUTTER_DIR"
  git clone --depth 1 -b stable https://github.com/flutter/flutter.git "$FLUTTER_DIR"
else
  echo "==> Using cached Flutter SDK at $FLUTTER_DIR"
fi

export PATH="$FLUTTER_DIR/bin:$PATH"
git config --global --add safe.directory "$FLUTTER_DIR" >/dev/null 2>&1 || true

echo "==> Configuring Flutter Web & fetching dependencies ..."
flutter --version
flutter config --enable-web --no-analytics
flutter pub get

DART_DEFINES=(
  "--dart-define=APP_ENV=${APP_ENV:-production}"
  "--dart-define=USE_FIREBASE=${USE_FIREBASE:-true}"
  "--dart-define=USE_DEV_MOCKS=${USE_DEV_MOCKS:-false}"
)

if [ -n "${GOOGLE_MAPS_API_KEY:-}" ]; then
  DART_DEFINES+=("--dart-define=GOOGLE_MAPS_API_KEY=${GOOGLE_MAPS_API_KEY}")
  echo "    GOOGLE_MAPS_API_KEY provided."
fi

if [ -n "${ERROR_REPORTING_ENDPOINT:-}" ]; then
  DART_DEFINES+=("--dart-define=ERROR_REPORTING_ENDPOINT=${ERROR_REPORTING_ENDPOINT}")
  echo "    ERROR_REPORTING_ENDPOINT provided."
fi

echo "==> [1/4] Building Consumer Web App (/) -> build/web ..."
flutter build web --release --no-wasm-dry-run --base-href=/ "${DART_DEFINES[@]}"

echo "==> [2/4] Building Admin Portal (/admin/) -> build/web/admin ..."
flutter build web --release --no-wasm-dry-run \
  --target=lib/admin_main.dart \
  --base-href=/admin/ \
  --output=build/web/admin \
  "${DART_DEFINES[@]}"

echo "==> [3/4] Staging Unified Landing Page (/landing/) -> build/web/landing ..."
rm -rf build/web/landing
cp -R landing_page build/web/landing

LANDING_INDEX="build/web/landing/index.html"
if [ ! -f "$LANDING_INDEX" ]; then
  echo "ERROR: Missing $LANDING_INDEX after copying landing_page/" >&2
  exit 1
fi

if ! grep -qiE '<base[[:space:]]+href=' "$LANDING_INDEX"; then
  if ! grep -qi '<head>' "$LANDING_INDEX"; then
    echo "ERROR: Could not find <head> in $LANDING_INDEX for <base href=\"/landing/\" /> injection." >&2
    exit 1
  fi
  awk '
    BEGIN { injected = 0 }
    !injected && /<head>/ {
      sub(/<head>/, "<head>\n  <base href=\"/landing/\" />")
      injected = 1
    }
    { print }
  ' "$LANDING_INDEX" > "${LANDING_INDEX}.tmp"
  mv "${LANDING_INDEX}.tmp" "$LANDING_INDEX"
  echo "    Injected <base href=\"/landing/\" /> into $LANDING_INDEX"
else
  echo "    <base href=...> already present in $LANDING_INDEX"
fi

# Ensure static health & guest tracking endpoints are staged
cp -f web/health.json build/web/health.json
mkdir -p build/web/track
cp -f web/track/index.html build/web/track/index.html

echo "==> [4/4] Stripping *.symbols debug files & verifying critical outputs ..."
find build/web -type f -name '*.symbols' -delete

REQUIRED_FILES=(
  "build/web/index.html"
  "build/web/admin/index.html"
  "build/web/landing/index.html"
  "build/web/track/index.html"
  "build/web/health.json"
  "build/web/js/mashwar_voice_bridge.js"
  "build/web/maps/mashwar_live_map.html"
)

MISSING=0
for f in "${REQUIRED_FILES[@]}"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: Missing critical build output: $f" >&2
    MISSING=1
  fi
done

if [ "$MISSING" -ne 0 ]; then
  echo "ERROR: Build verification failed due to missing critical files." >&2
  exit 1
fi

echo "=== MASHWAR Vercel Build Verified Successfully ==="
