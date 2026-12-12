#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
flutter_version=3.50.3
sdk_dir=$(mktemp -d)
trap 'rm -rf -- "$sdk_dir"' EXIT

git clone --depth 1 --branch "$flutter_version" \
  https://github.com/flutter/flutter.git "$sdk_dir/flutter"
flutter="$sdk_dir/flutter/bin/flutter"

"$flutter" pub get --enforce-lockfile
"$flutter" build web --no-pub --no-web-resources-cdn \
  --output=build/cloudflare \
  --dart-define=LOCAL_BACKEND=true \
  --dart-define=PUBLIC_BACKEND=true
