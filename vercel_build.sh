#!/usr/bin/env bash
set -euo pipefail

FLUTTER_DIR="$HOME/flutter"

if [ ! -d "$FLUTTER_DIR" ]; then
  git clone https://github.com/flutter/flutter.git --depth 1 -b stable "$FLUTTER_DIR"
fi

export PATH="$FLUTTER_DIR/bin:$PATH"

flutter --version
flutter config --enable-web
flutter pub get

# Strip accidental newlines/carriage returns/whitespace from Vercel env vars
CLEAN_SUPABASE_URL="$(printf '%s' "${SUPABASE_URL:-}" | tr -d '\r\n' | xargs || true)"
CLEAN_SUPABASE_PUBLIC_KEY="$(printf '%s' "${SUPABASE_PUBLIC_KEY:-}" | tr -d '\r\n' | xargs || true)"

DART_DEFINES=()
if [ -n "$CLEAN_SUPABASE_URL" ]; then
  DART_DEFINES+=("--dart-define=SUPABASE_URL=${CLEAN_SUPABASE_URL}")
fi
if [ -n "$CLEAN_SUPABASE_PUBLIC_KEY" ]; then
  DART_DEFINES+=("--dart-define=SUPABASE_PUBLIC_KEY=${CLEAN_SUPABASE_PUBLIC_KEY}")
fi

if [ "${#DART_DEFINES[@]}" -gt 0 ]; then
  flutter build web --release "${DART_DEFINES[@]}"
else
  flutter build web --release
fi
