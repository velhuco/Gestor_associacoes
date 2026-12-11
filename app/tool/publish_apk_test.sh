#!/usr/bin/env bash
# Tests publish_apk.sh against the local Supabase stack. Run from the repo root after
#   eval "$(npx supabase status -o env | sed 's/^/export /')"
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
export SUPABASE_URL="$API_URL" SUPABASE_SERVICE_ROLE_KEY="$SERVICE_ROLE_KEY"
rest() { curl -sS "$SUPABASE_URL/rest/v1/$1" -H "apikey: $SERVICE_ROLE_KEY" -H "authorization: Bearer $SERVICE_ROLE_KEY" "${@:2}"; }
cfg() { rest "app_config?key=eq.$1&select=value" | sed -E 's/.*"value":"([^"]*)".*/\1/'; }
fail() { echo "FAIL: $*"; exit 1; }

old_version=$(cfg latest_app_version); old_url=$(cfg apk_url)
version="9.$(date +%s).$RANDOM"
apk=$(mktemp --suffix=.apk); head -c 4096 /dev/urandom > "$apk"
cleanup() {
  rest app_config -X POST -H 'prefer: resolution=merge-duplicates' -H 'content-type: application/json' \
    -d "[{\"key\":\"latest_app_version\",\"value\":\"$old_version\"},{\"key\":\"apk_url\",\"value\":\"$old_url\"}]" >/dev/null
  curl -sS -X DELETE "$SUPABASE_URL/storage/v1/object/releases/gestor-atletas-$version.apk" \
    -H "authorization: Bearer $SERVICE_ROLE_KEY" >/dev/null || true
  rm -f "$apk"
}
trap cleanup EXIT

if "$here/publish_apk.sh" "$apk" "1.2" >/dev/null 2>&1; then fail "accepted version 1.2"; fi
echo "ok - refuses a version that is not x.y.z"

url=$("$here/publish_apk.sh" "$apk" "$version")
[ "$url" = "$SUPABASE_URL/storage/v1/object/public/releases/gestor-atletas-$version.apk" ] || fail "url was $url"
echo "ok - prints the public URL"

curl -sSf -o "$apk.down" "$url"; cmp -s "$apk" "$apk.down" || fail "downloaded bytes differ"; rm -f "$apk.down"
echo "ok - anyone can download the same file"

[ "$(cfg latest_app_version)" = "$version" ] || fail "latest_app_version not set"
[ "$(cfg apk_url)" = "$url" ] || fail "apk_url not set"
echo "ok - app_config points the app at the new version"

if "$here/publish_apk.sh" "$apk" "$version" >/dev/null 2>&1; then fail "overwrote an existing release"; fi
echo "ok - an existing release is never overwritten"
echo "all passed"
