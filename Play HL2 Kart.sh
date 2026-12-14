#!/bin/sh
# Runs Half-Life 2: Kart with Godot 4.7 on Linux and the Steam Deck.
# The release download carries Godot in runtime/godot. From source it uses the GODOT
# environment variable, the Steam copy of Godot Engine, or "godot4" / "godot" on PATH.
# On the first start the game builds its content from your Half-Life 2 and Half-Life.
# On a Steam Deck: add this file to Steam as a non-Steam game (Desktop Mode), then start it
# from Gaming Mode like any other game.
here="$(cd "$(dirname "$0")" && pwd)"

if [ -x "$here/runtime/godot/godot" ]; then
    GODOT="$here/runtime/godot/godot"
elif [ -z "$GODOT" ]; then
    for lib in "$HOME/.local/share/Steam" "$HOME/.steam/steam" \
        "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam" "$HOME/snap/steam/common/.local/share/Steam"; do
        if [ -x "$lib/steamapps/common/Godot Engine/godot.linuxbsd.editor.x86_64" ]; then
            GODOT="$lib/steamapps/common/Godot Engine/godot.linuxbsd.editor.x86_64"
            break
        fi
    done
    if [ -z "$GODOT" ]; then
        GODOT="$(command -v godot4 || command -v godot || true)"
    fi
fi

if [ -z "$GODOT" ]; then
    echo "Godot 4.7 was not found. Download the release from"
    echo "https://github.com/NVG-Games/hl2-kart/releases (it includes everything),"
    echo "or install Godot 4.7 and set GODOT to its path."
    exit 1
fi

exec "$GODOT" --path "$here" "$@"
