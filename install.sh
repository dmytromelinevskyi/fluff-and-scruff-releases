#!/bin/bash
# Installs (or reinstalls) the latest Fluff & Scruff into /Applications and opens it.
#   curl -fsSL https://raw.githubusercontent.com/dmytromelinevskyi/fluff-and-scruff-releases/main/install.sh | bash
set -euo pipefail

REPO="dmytromelinevskyi/fluff-and-scruff-releases"
APP="Fluff & Scruff.app"
# Only a copy signed by Fluff's author with Apple's Developer ID, which nobody else can make: the same rule as in the app's own updates (Updater.swift).
OURS='identifier "app.fluffandscruff.mac" and anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = "4F3PJ9MYAC"'

# Everything in one function, called on the last line: a download cut in the middle runs nothing.
main() {
    echo "🐾 Fluff & Scruff…"
    URL=$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" \
        | grep -o '"browser_download_url": *"[^"]*\.zip"' | head -1 | sed -E 's/.*"(https[^"]+)"/\1/') || true
    case "$URL" in
        "https://github.com/$REPO/releases/download/"*) ;;
        *) echo "Release not found — check the internet connection and try again." >&2; exit 1 ;;
    esac

    TMP=$(mktemp -d)
    trap 'rm -rf "$TMP"' EXIT
    curl -fL --proto '=https' --progress-bar "$URL" -o "$TMP/app.zip"
    ditto -x -k "$TMP/app.zip" "$TMP/new"
    NEW="$TMP/new/$APP"
    [ -d "$NEW" ] || { echo "No $APP in the release." >&2; exit 1; }
    if ! codesign --verify --deep --strict --all-architectures -R="$OURS" "$NEW" 2>/dev/null; then
        echo "The download isn't signed by Fluff's author, so nothing was changed. Try again later." >&2
        exit 1
    fi

    DEST="/Applications"
    if [ ! -w "$DEST" ]; then
        DEST="$HOME/Applications"
        mkdir -p "$DEST"
    fi

    # The new copy lies next to the old one first, so there is no moment without either.
    # Stopped halfway (Ctrl-C, a closed window), the old one goes back before anything is thrown away.
    STAGE=$(mktemp -d "$DEST/.fluff-install.XXXXXX")
    trap '[ -e "$STAGE/old.app" ] && [ ! -e "$DEST/$APP" ] && mv "$STAGE/old.app" "$DEST/$APP"; rm -rf "$TMP" "$STAGE"' EXIT
    trap 'exit 130' INT TERM HUP
    ditto "$NEW" "$STAGE/$APP"

    # The copy that is there quits first, by its name: versions up to 1.1.2 have another bundle ID.
    pkill -x "Fluff & Scruff" >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        pgrep -x "Fluff & Scruff" >/dev/null 2>&1 || break
        sleep 0.5
    done
    if [ -e "$DEST/$APP" ]; then mv "$DEST/$APP" "$STAGE/old.app"; fi
    if ! mv "$STAGE/$APP" "$DEST/$APP"; then
        if [ -e "$STAGE/old.app" ]; then mv "$STAGE/old.app" "$DEST/$APP"; fi
        echo "Couldn't put $APP into $DEST." >&2
        exit 1
    fi

    open "$DEST/$APP"
    VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$DEST/$APP/Contents/Info.plist")
    echo "✅ Fluff & Scruff $VERSION → $DEST"
    echo "Пухлик готовий! · Fluff is ready!"
}

main
