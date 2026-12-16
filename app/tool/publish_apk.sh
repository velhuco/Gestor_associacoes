#!/usr/bin/env bash
# Publishes a signed APK: uploads it to the public Storage bucket "releases" (never overwriting an
# existing version) and then points app_config at it, which shows "Nova versão disponível" in the app.
# Usage: publish_apk.sh <path/to/app-release.apk> <x.y.z>
# Env: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY (from the release workflow's secrets; never in the app or web).
# Prints the public download URL.
set -euo pipefail

apk="${1:?usage: publish_apk.sh <apk> <x.y.z>}"
version="${2:?usage: publish_apk.sh <apk> <x.y.z>}"
: "${SUPABASE_URL:?SUPABASE_URL is required}"
: "${SUPABASE_SERVICE_ROLE_KEY:?SUPABASE_SERVICE_ROLE_KEY is required}"

[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Version must be x.y.z, got '$version'" >&2; exit 2; }
[ -s "$apk" ] || { echo "APK not found or empty: $apk" >&2; exit 2; }

base="${SUPABASE_URL%/}"
name="gestor-atletas-$version.apk"
auth=(-H "apikey: $SUPABASE_SERVICE_ROLE_KEY" -H "authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY")

# x-upsert: false makes Storage refuse a name that already exists.
code=$(curl -sS -o /dev/stderr -w '%{http_code}' -X POST "$base/storage/v1/object/releases/$name" "${auth[@]}" \
  -H 'content-type: application/vnd.android.package-archive' -H 'x-upsert: false' --data-binary "@$apk")
if [ "$code" != "200" ]; then echo "Upload refused (HTTP $code): $name" >&2; exit 1; fi

url="$base/storage/v1/object/public/releases/$name"
code=$(curl -sS -o /dev/stderr -w '%{http_code}' -X POST "$base/rest/v1/app_config" "${auth[@]}" \
  -H 'content-type: application/json' -H 'prefer: resolution=merge-duplicates,return=minimal' \
  -d "[{\"key\":\"latest_app_version\",\"value\":\"$version\"},{\"key\":\"apk_url\",\"value\":\"$url\"}]")
case "$code" in 200|201|204) ;; *) echo "app_config update failed (HTTP $code)" >&2; exit 1 ;; esac

echo "$url"
