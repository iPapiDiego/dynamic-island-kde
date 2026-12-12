#!/usr/bin/env bash
# Fails when a string in the sources has no Spanish: translations.sh LUPDATE SOURCE_DIR
set -eu
tmp=$(mktemp -d)
trap 'rm -rf "${tmp:?}"' EXIT
cp "$2/i18n/dynamic-island_es.ts" "$tmp/es.ts"
"$1" -silent "$2/src" "$2/qml" -ts "$tmp/es.ts"
missing=$(grep -c 'type="unfinished"' "$tmp/es.ts" || true)
if [ "$missing" != 0 ]; then
    echo "$missing strings without a translation:"
    grep -B3 'type="unfinished"' "$tmp/es.ts" | grep '<source>' | head -40
    exit 1
fi
