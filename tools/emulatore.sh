#!/bin/bash
# Prova di LibriMela nell'emulatore di KOReader (WSL, ambiente ~/koreader-dev).
#
# Uso (dentro WSL):
#   emulatore.sh sync              copia plugin, font e style tweak di questo repository
#   emulatore.sh start             sync + avvia l'emulatore senza finestra (Xvfb :78),
#                                  schermo del Kindle Colorsoft (1264x1680, 300 dpi, colori);
#                                  resta in primo piano finché l'emulatore gira
#   emulatore.sh stop              chiude emulatore e Xvfb
#   emulatore.sh tap X Y           tocco (clic) alle coordinate dello schermo
#   emulatore.sh hold X Y          pressione lunga
#   emulatore.sh swipe X1 Y1 X2 Y2 scorrimento
#   emulatore.sh drag X1 Y1 X2 Y2  pressione, spostamento lento, rilascio (selezione di testo)
#   emulatore.sh key TASTO         tasto (xdotool: F1 = Menu, Escape, Return, Right, Left…)
#   emulatore.sh type TESTO        scrive del testo
#   emulatore.sh shot NOME         screenshot in $OUT/NOME.png (+ copia ridotta in $SHOTS)
#   emulatore.sh log [N]           ultime N righe del registro (predefinito 40)
#   emulatore.sh errors            righe di errore Lua nel registro
#   emulatore.sh reset             cancella il profilo di prova (riparte da zero)
#
# Profilo separato ($KO_HOME_LM): Apple Books Experience 2.x, TachiKindle e kindlemtp
# disattivati; SimpleUI e Tascabile restano attivi per provare l'integrazione.
# Il profilo del Kindle e gli altri profili dell'emulatore non vengono toccati.
set -u
source "$HOME/koreader-dev/env.sh"
REPO="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
OUT="${OUT:-$KODEV/out/librimela}"
SHOTS="${SHOTS:-}"
W=1264 H=1680 DPI=300
KO_HOME_LM="${KO_HOME_LM:-$KODEV/ko_home_librimela}"
BOOKS="${BOOKS:-$KODEV/books_librimela}"
DISP=:78
mkdir -p "$OUT"

sync_plugin() {
    mkdir -p "$PLUGINS_DIR/librimela.koplugin" "$KODEV/librimela_fonts" "$KO_HOME_LM/styletweaks"
    rsync -a --delete "$REPO/src/koreader/plugins/librimela.koplugin/" "$PLUGINS_DIR/librimela.koplugin/"
    rsync -a "$REPO/src/koreader/fonts/applebooks" "$KODEV/librimela_fonts/"
    [ -d "$REPO/src/koreader/styletweaks" ] && rsync -a "$REPO/src/koreader/styletweaks/" "$KO_HOME_LM/styletweaks/"
    # On the Kindle the data folder IS the koreader folder, so LibriMela looks
    # for its fonts in ./fonts/applebooks. The emulator keeps them apart: link
    # them into ./fonts (resources/fonts), hidden from that submodule's git status.
    local fonts="$KOREADER/resources/fonts"
    ln -sfn "$KODEV/librimela_fonts/applebooks" "$fonts/applebooks"
    local ex
    ex="$(git -C "$fonts" rev-parse --git-path info/exclude 2>/dev/null)"
    if [ -n "$ex" ]; then
        case "$ex" in /*) ;; *) ex="$fonts/$ex" ;; esac
        mkdir -p "$(dirname "$ex")"
        grep -qxF "/applebooks" "$ex" 2>/dev/null || echo "/applebooks" >> "$ex"
    fi
    "$KODEV/link-plugins.sh" >/dev/null
}

profile() {
    mkdir -p "$KO_HOME_LM" "$BOOKS"
    local s="$KO_HOME_LM/settings.reader.lua"
    if [ ! -e "$s" ]; then
        printf 'return {\n    ["quickstart_shown_version"] = 999999999999,\n    ["language"] = "it",\n    ["color_rendering"] = true,\n    ["auto_suspend_timeout_seconds"] = -1,\n    ["home_dir"] = "%s",\n    ["lastdir"] = "%s",\n    ["plugins_disabled"] = { ["applebooks-experience"] = true, ["tachikindle"] = true, ["kindlemtp"] = true },\n}\n' "$BOOKS" "$BOOKS" > "$s"
    fi
}

x() { DISPLAY=$DISP "$@"; }

case "${1:-}" in
    sync) sync_plugin ;;
    start)
        [ "${NOSYNC:-0}" = 1 ] || sync_plugin
        profile
        pkill -f "Xvfb $DISP" 2>/dev/null; sleep 0.5
        Xvfb $DISP -screen 0 ${W}x${H}x24 -nolisten tcp >/dev/null 2>&1 &
        echo $! > "$OUT/xvfb.pid"
        sleep 1
        cd "$KOREADER" || exit 1
        unset WAYLAND_DISPLAY
        export SDL_VIDEO_DRIVER=x11 DISPLAY=$DISP KO_HOME="$KO_HOME_LM"
        echo "emulatore avviato (log: $OUT/emulator.log)"
        exec ./kodev run -b -W $W -H $H -D $DPI "${2:-$BOOKS}" > "$OUT/emulator.log" 2>&1 < /dev/null
        ;;
    stop)
        pkill -f "KO_HOME=$KO_HOME_LM" 2>/dev/null
        pkill -f "reader.lua" 2>/dev/null; pkill -f "luajit.*reader" 2>/dev/null
        [ -e "$OUT/xvfb.pid" ] && kill "$(cat "$OUT/xvfb.pid")" 2>/dev/null
        pkill -f "Xvfb $DISP" 2>/dev/null
        true ;;
    reset) rm -rf "$KO_HOME_LM" ;;
    tap) x xdotool mousemove "$2" "$3" click 1 ;;
    hold) x xdotool mousemove "$2" "$3" mousedown 1 sleep 1.2 mouseup 1 ;;
    swipe) x xdotool mousemove "$2" "$3" mousedown 1 mousemove --sync "$4" "$5" mouseup 1 ;;
    drag) x xdotool mousemove "$2" "$3" mousedown 1 sleep 1.2 mousemove --sync "$4" "$5" sleep 0.3 mouseup 1 ;;
    key) x xdotool key "$2" ;;
    type) shift; x xdotool type --delay 60 -- "$*" ;;
    shot)
        x import -window root "$OUT/$2.png"
        # resize on the Linux side, then copy: ImageMagick writing straight to /mnt/c can time out
        if [ -n "$SHOTS" ]; then convert "$OUT/$2.png" -resize 50% "/tmp/emu-$2.png" && cp "/tmp/emu-$2.png" "$SHOTS/"; fi
        echo "$OUT/$2.png" ;;
    log) tail -n "${2:-40}" "$OUT/emulator.log" ;;
    errors) grep -nE 'ERROR|stack traceback|attempt to (index|call|compare|perform|concatenate)|\.lua:[0-9]+: ' "$OUT/emulator.log" || echo "(nessun errore)" ;;
    *) sed -n '2,21p' "$0"; exit 64 ;;
esac
