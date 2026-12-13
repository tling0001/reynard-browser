#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
FIREFOX_DIR="$ROOT_DIR/engine/firefox"
EXPECTED_TAG="$(tr -d '\000\r' < "$ROOT_DIR/engine/release.txt" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

[ -d "$FIREFOX_DIR/.git" ] || [ -f "$FIREFOX_DIR/.git" ] || fail "Gecko submodule is not initialized. Run tools/development/update-gecko.sh first."

ACTUAL_COMMIT="$(git -C "$FIREFOX_DIR" rev-parse HEAD)"
ACTUAL_TAG="$(git -C "$FIREFOX_DIR" describe --tags --exact-match HEAD 2>/dev/null || true)"
[ "$ACTUAL_TAG" = "$EXPECTED_TAG" ] || fail "Gecko checkout is not at $EXPECTED_TAG (found tag: ${ACTUAL_TAG:-none}, commit: $ACTUAL_COMMIT)."

IOS_ENTRY="$FIREFOX_DIR/mobile/ios/app.mozbuild"
ABOUT_BUILD="$FIREFOX_DIR/browser/components/about/moz.build"
ABOUT_CONF="$FIREFOX_DIR/browser/components/about/components.conf"
ABOUT_CPP="$FIREFOX_DIR/browser/components/about/AboutRedirector.cpp"
PREFS_JAR="$FIREFOX_DIR/browser/components/preferences/jar.mn"
PREFS_BUILD="$FIREFOX_DIR/browser/components/preferences/moz.build"
PREFS_XHTML="$FIREFOX_DIR/browser/components/preferences/preferences.xhtml"

for file in "$IOS_ENTRY" "$ABOUT_BUILD" "$ABOUT_CONF" "$ABOUT_CPP" "$PREFS_JAR" "$PREFS_BUILD" "$PREFS_XHTML"; do
  [ -f "$file" ] || fail "Expected pinned-source file is missing: $file"
done

echo "Gecko tag: $ACTUAL_TAG"
echo "Gecko commit: $ACTUAL_COMMIT"
echo
echo "== iOS app build entry point =="
cat "$IOS_ENTRY"
echo
echo "== Desktop about-page registration =="
grep -n -E "preferences|browsercomps|AboutRedirector" "$ABOUT_CONF" "$ABOUT_BUILD" "$ABOUT_CPP" || true
echo
echo "== Preferences page resource entry =="
grep -n -E "preferences.xhtml|preferences.js|main.js|privacy.js|search.js|sync.js" "$PREFS_JAR" || true
echo
echo "== Preferences frontend browser-chrome dependencies =="
grep -oE '(chrome://browser/|resource://(gre|autofill)/|moz-src:///browser/)[^" ]+' "$PREFS_XHTML" "$FIREFOX_DIR/browser/components/preferences/main.js" 2>/dev/null | sort -u | sed -n '1,100p' || true
echo
echo "== Build graph conclusion =="
if grep -q 'browser/components' "$IOS_ENTRY"; then
  echo "The iOS entry point contains a browser-components reference; inspect its exact dependency closure."
else
  echo "The iOS entry point does not include the desktop browser-components graph."
fi
if grep -q 'preferences' "$ABOUT_CONF" && grep -q 'chrome://browser/content/preferences/preferences.xhtml' "$ABOUT_CPP"; then
  echo "The pinned desktop source registers about:preferences and redirects it to the Firefox browser-chrome preferences page."
else
  fail "Could not confirm the expected desktop about:preferences registration/redirect."
fi

echo
echo "This is a source/build-graph audit only. It does not prove that the page can be linked, packaged, or run on iOS."
