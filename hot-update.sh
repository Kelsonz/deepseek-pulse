#!/bin/bash
# Update a running DeepSeek Pulse copy in place after rebuilding.
# This is a local development helper: it avoids reinstalling the DMG.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="DeepSeek Pulse"
DIST_APP="$ROOT/dist/$APP_NAME.app"
BUNDLE_ID="com.kelsonz.deepseek-pulse"
AUTO_KEY="deepseekPulse.autoHotReload"
WATCH=0
[ "${1:-}" = "--watch" ] && WATCH=1

auto_enabled() {
    local value
    value="$(defaults read "$BUNDLE_ID" "$AUTO_KEY" 2>/dev/null || echo 1)"
    [ "$value" = "1" ] || [ "$value" = "true" ]
}

running_app() {
    local line command target
    line="$(pgrep -fl "$APP_NAME.app/Contents/MacOS/DeepSeekPulse" | head -1 || true)"
    [ -n "$line" ] || return 1
    command="${line#* }"
    target="${command%%/Contents/MacOS/DeepSeekPulse}"
    [ -n "$target" ] && [ "$target" != "$command" ] || return 1
    printf '%s\n' "$target"
}

restart_app() {
    local app="$1"
    pkill -f "$app/Contents/MacOS/DeepSeekPulse" 2>/dev/null || true
    sleep 0.6
    open -n "$app"
}

hot_update_once() {
    "$ROOT/build.sh"

    local target
    if ! target="$(running_app)"; then
        open "$DIST_APP"
        return
    fi

    if [ "$target" != "$DIST_APP" ]; then
        if [ ! -w "$(dirname "$target")" ]; then
            echo "warning: cannot replace $target (no write permission)." >&2
            echo "Move the app to ~/Applications or update it manually." >&2
            return 1
        fi
        local temp="${target}.new.$$"
        rm -rf "$temp"
        ditto "$DIST_APP" "$temp"
        rm -rf "$target"
        mv "$temp" "$target"
        echo "Replaced $target with the new build."
    else
        echo "Rebuilt $DIST_APP."
    fi

    if auto_enabled; then
        echo "Auto hot reload will relaunch the app."
    else
        restart_app "$target"
        echo "Auto hot reload is off; restarted the app directly."
    fi
}

if [ "$WATCH" -eq 1 ]; then
    echo "Watching Sources/ and Resources/ for changes… (Ctrl-C to stop)"
    hot_update_once
    marker="$(mktemp)"
    trap 'rm -f "$marker"' EXIT
    touch "$marker"
    while true; do
        sleep 1
        changed="$(find "$ROOT/Sources" "$ROOT/Resources" -type f -newer "$marker" -print -quit)"
        if [ -n "$changed" ]; then
            sleep 0.5
            hot_update_once
            touch "$marker"
        fi
    done
else
    hot_update_once
fi
