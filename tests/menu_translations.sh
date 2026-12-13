#!/usr/bin/env bash
# The menu's texts come from Kickoff's translation catalogue, already installed with Plasma. Its
# default catalogue (plasma_applet_<its own id>) doesn't exist, so a plain i18n() shows in English.
cd "$(dirname "$0")/../menu/package" || exit 1
if grep -rnE '\bi18n(c|p|cp)?\(' --include='*.qml' --include='*.js' contents | grep -v 'function createFavoriteActions' | grep -vE 'code/tools\.js:'; then
    echo "FAIL: these show in English: use the i18nd* form with plasma_applet_org.kde.plasma.kickoff"
    exit 1
fi
grep -rq 'i18nd' contents || { echo "FAIL: no translated text found"; exit 1; }
# tools.js gets the translating function from its caller.
if grep -rnE '^\s*i18n,\s*$|createFavoriteActions\(i18n\b' --include='*.qml' contents; then
    echo "FAIL: tools.js is handed the default catalogue"
    exit 1
fi
