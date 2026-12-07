#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.1}"
FLUTTER_HOME="${HOME}/.cache/fieldtrack/flutter-${FLUTTER_VERSION}"

: "${SUPABASE_URL:?Set SUPABASE_URL in the Vercel project environment}"
: "${SUPABASE_ANON_KEY:?Set SUPABASE_ANON_KEY in the Vercel project environment}"
: "${FACE_VERIFY_URL:?Set FACE_VERIFY_URL in the Vercel project environment}"

case "$SUPABASE_URL" in
  https://*) ;;
  *) echo "SUPABASE_URL must use https://" >&2; exit 1 ;;
esac
case "$FACE_VERIFY_URL" in
  https://*) ;;
  *) echo "FACE_VERIFY_URL must use https://" >&2; exit 1 ;;
esac

FACE_REQUIRE_BLINK="${FACE_REQUIRE_BLINK:-false}"
case "$FACE_REQUIRE_BLINK" in
  true|false) ;;
  *) echo "FACE_REQUIRE_BLINK must be true or false" >&2; exit 1 ;;
esac

if command -v flutter >/dev/null 2>&1; then
  FLUTTER_BIN="$(command -v flutter)"
else
  FLUTTER_BIN="${FLUTTER_HOME}/bin/flutter"
  if [ ! -x "$FLUTTER_BIN" ]; then
    CACHE_ROOT="$(dirname "$FLUTTER_HOME")"
    ARCHIVE="$(mktemp)"
    EXTRACT_DIR="$(mktemp -d)"
    trap 'rm -f "$ARCHIVE"; rm -rf "$EXTRACT_DIR"' EXIT

    mkdir -p "$CACHE_ROOT"
    curl --fail --location --silent --show-error \
      "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
      --output "$ARCHIVE"
    tar -xJf "$ARCHIVE" -C "$EXTRACT_DIR"
    mv "$EXTRACT_DIR/flutter" "$FLUTTER_HOME"
  fi
fi

"$FLUTTER_BIN" config --no-analytics
cd "$PROJECT_ROOT/apps/employee"
"$FLUTTER_BIN" pub get

BUILD_DEFINES=(
  "--dart-define=SUPABASE_URL=${SUPABASE_URL}"
  "--dart-define=SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY}"
  "--dart-define=FACE_VERIFY_URL=${FACE_VERIFY_URL}"
  "--dart-define=FACE_REQUIRE_BLINK=${FACE_REQUIRE_BLINK}"
)
if [ -n "${FIELDTRACK_ROUTING_URL:-}" ]; then
  BUILD_DEFINES+=("--dart-define=FIELDTRACK_ROUTING_URL=${FIELDTRACK_ROUTING_URL}")
fi

"$FLUTTER_BIN" build web --release --no-pub "${BUILD_DEFINES[@]}"
