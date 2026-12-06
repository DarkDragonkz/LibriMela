#!/bin/bash
# Prova di LibriMela nell'emulatore di KOReader (WSL, ambiente ~/koreader-dev).
#
# Uso (dentro WSL):
#   emulatore.sh sync              copia plugin, font e style tweak di questo repository
#   emulatore.sh start             sync + avvia l'emulatore senza finestra (Xvfb :78),
#                                  schermo del Kindle Colorsoft (1272x1696 come lo riporta KOReader, 300 dpi, colori);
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
#   emulatore.sh kindle DIR        importa una copia del Kindle: DIR/ko = cartella koreader
#                                  (settings, styletweaks, settings.reader.lua, history.lua,
#                                  fonts/applebooks, plugins/simpleui e tascabile, git-rev),
#                                  DIR/Books = libri con le cartelle .sdr
#   KINDLE=1 emulatore.sh start    usa la copia del Kindle: stesse impostazioni, stessi font,
#                                  stessi SimpleUI e Tascabile, stessi libri e posizioni
#
# Profilo separato ($KO_HOME_LM): Apple Books Experience 2.x, TachiKindle e kindlemtp
# disattivati; SimpleUI e Tascabile restano attivi per provare l'integrazione.
# Il profilo del Kindle e gli altri profili dell'emulatore non vengono toccati.
set -u
source "$HOME/koreader-dev/env.sh"
REPO="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
OUT="${OUT:-$KODEV/out/librimela}"
SHOTS="${SHOTS:-}"
# KOReader on the Colorsoft: "framebuffer resolution: { h = 1696, w = 1272 }" (crash.log)
W=${W:-1272} H=${H:-1696} DPI=${DPI:-300}  # Paperwhite 5: W=1236 H=1648
KO_HOME_LM="${KO_HOME_LM:-$KODEV/ko_home_librimela}"
BOOKS="${BOOKS:-$KODEV/books_librimela}"
DISP=:78
# copy of the Kindle: /mnt/us becomes $KINDLE_US (koreader = data folder, Books)
KINDLE_US="${KINDLE_US:-$KODEV/kindle_us}"
if [ "${KINDLE:-0}" = 1 ]; then
    KO_HOME_LM="$KINDLE_US/koreader"
    BOOKS="$KINDLE_US/Books"
fi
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
        printf 'return {\n    ["quickstart_shown_version"] = 999999999999,\n    ["language"] = "it_IT",\n    ["color_rendering"] = true,\n    ["auto_suspend_timeout_seconds"] = -1,\n    ["home_dir"] = "%s",\n    ["lastdir"] = "%s",\n    ["plugins_disabled"] = { ["applebooks-experience"] = true, ["tachikindle"] = true, ["kindlemtp"] = true },\n}\n' "$BOOKS" "$BOOKS" > "$s"
    fi
}

# Mirror of the Kindle for the emulator. Read-only on the source: DIR is a copy
# taken off the device. Paths /mnt/us/... in settings, history and sidecars are
# rewritten; plugins that only make sense on one side are disabled.
kindle_import() {
    local src="$1"
    [ -d "$src/ko" ] || { echo "manca $src/ko (copia della cartella koreader del Kindle)"; exit 1; }
    rm -rf "$KINDLE_US"
    mkdir -p "$KINDLE_US/koreader" "$KINDLE_US/Books"
    rsync -a "$src/ko/" "$KINDLE_US/koreader/"
    [ -d "$src/Books" ] && rsync -a "$src/Books/" "$KINDLE_US/Books/"
    grep -rlZ --include='*.lua' "/mnt/us/" "$KINDLE_US" | xargs -0 -r sed -i "s#/mnt/us/#$KINDLE_US/#g"
    local s="$KINDLE_US/koreader/settings.reader.lua"
    # kindlemtp needs the Kindle's USB stack; Apple Books Experience and helloworld exist only in the emulator
    if grep -q '\["plugins_disabled"\] = {' "$s"; then
        sed -i '/\["plugins_disabled"\] = {/a\        ["kindlemtp"] = true, ["applebooks-experience"] = true, ["helloworld"] = true,' "$s"
    else
        sed -i '0,/^return {/s//return {\n    ["plugins_disabled"] = { ["kindlemtp"] = true, ["applebooks-experience"] = true, ["helloworld"] = true },/' "$s"
    fi
    sed -i 's/\["auto_suspend_timeout_seconds"\] = [0-9]*/["auto_suspend_timeout_seconds"] = -1/' "$s"
    # the Kindle's KOReader takes its language from the system (Italian here) when
    # settings.reader.lua has none; the emulator would fall back to English
    grep -q '\["language"\]' "$s" || sed -i "0,/^return {/s//return {\n    [\"language\"] = \"${KINDLE_LANG:-it}\",/" "$s"
    kindle_rev
    echo "copia del Kindle pronta in $KINDLE_US"
}

# KOReader of the emulator vs the Kindle's (git-rev, e.g. v2026.07.2-359-gb32d91a_...)
kindle_rev() {
    local f="$KINDLE_US/koreader/git-rev" want have
    [ -e "$f" ] || return 0
    want="$(sed -n 's/.*-g\([0-9a-f]\{7,\}\).*/\1/p' "$f")"
    have="$(git -C "$KOREADER" rev-parse --short=7 HEAD)"
    if [ -n "$want" ] && [ "${have:0:7}" != "${want:0:7}" ]; then
        echo "ATTENZIONE: KOReader dell'emulatore $have, del Kindle $want (cd $KOREADER && git checkout --detach $want)"
    fi
}

# the Kindle's own SimpleUI and Tascabile instead of the development copies
kindle_plugins() {
    local p
    for p in simpleui tascabile; do
        [ -d "$KINDLE_US/koreader/plugins/$p.koplugin" ] && ln -sfn "$KINDLE_US/koreader/plugins/$p.koplugin" "$KOREADER/plugins/$p.koplugin"
    done
}

x() { DISPLAY=$DISP "$@"; }

case "${1:-}" in
    sync) sync_plugin ;;
    start)
        [ "${NOSYNC:-0}" = 1 ] || sync_plugin
        if [ "${KINDLE:-0}" = 1 ]; then
            [ -e "$KO_HOME_LM/settings.reader.lua" ] || { echo "prima: emulatore.sh kindle DIR"; exit 1; }
            kindle_plugins; kindle_rev
        else
            profile
        fi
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
        # KOReader turns SIGTERM into a normal quit and then writes history.lua,
        # settings and sidecars: wait for it before killing anything else
        # (killing it or the X server mid-write left a 0-byte history.lua, 06/12/2026)
        # and keep a copy: if history.lua still ends up empty, the copy goes back
        H="$KO_HOME_LM/history.lua"
        [ -s "$H" ] && cp "$H" "$OUT/history.lua.before-stop"
        pkill -TERM -f "KO_HOME=$KO_HOME_LM" 2>/dev/null
        pkill -TERM -f "luajit.*reader" 2>/dev/null
        for _ in $(seq 1 30); do
            pgrep -f "luajit.*reader" >/dev/null 2>&1 || break
            sleep 0.5
        done
        pkill -KILL -f "luajit.*reader" 2>/dev/null
        [ -e "$OUT/xvfb.pid" ] && kill "$(cat "$OUT/xvfb.pid")" 2>/dev/null
        pkill -f "Xvfb $DISP" 2>/dev/null
        if [ -e "$H" ] && [ ! -s "$H" ] && [ -s "$OUT/history.lua.before-stop" ]; then
            cp "$OUT/history.lua.before-stop" "$H"; echo "history.lua vuoto: ripristinato dalla copia"
        fi
        true ;;
    reset) rm -rf "$KO_HOME_LM" ;;
    kindle) kindle_import "${2:?cartella con ko/ e Books/}" ;;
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
    *) sed -n '2,27p' "$0"; exit 64 ;;
esac
