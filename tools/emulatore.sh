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
#   emulatore.sh shot NOME --colorsoft[=colori]
#                                  screenshot ripassato col modello dello schermo Colorsoft
#                                  (waveform normale, o a colori: GCC16/GLRC16) in NOME-colorsoft.png
#   emulatore.sh log [N]           ultime N righe del registro (predefinito 40)
#   emulatore.sh errors            righe di errore Lua nel registro
#   emulatore.sh reset             cancella il profilo di prova (riparte da zero)
#   emulatore.sh kindle DIR        importa una copia del Kindle: DIR/ko = cartella koreader
#                                  (settings, styletweaks, settings.reader.lua, history.lua,
#                                  fonts/applebooks, plugins/tascabile, git-rev),
#                                  DIR/Books = libri con le cartelle .sdr
#   KINDLE=1 emulatore.sh start    usa la copia del Kindle: stesse impostazioni, stessi font,
#                                  stesso Tascabile, stessi libri e posizioni; i plugin vengono
#                                  solo dall'emulatore (la cartella plugins della copia non
#                                  si legge più: prima ogni plugin si caricava due volte)
#   COLORSOFT_SIM=1 emulatore.sh start
#                                  simulazione dello schermo Colorsoft dal vivo: ogni refresh
#                                  usa il waveform che userebbe il Kindle e passa per il modello
#                                  del pannello (tools/colorsoft_sim, solo sviluppo, mai nello zip;
#                                  taratura in tools/colorsoft_sim/colorsoft_sim.lua). Conteggi
#                                  di waveform e lampi nel registro (righe «ColorsoftSim:»).
#                                  COLORSOFT_SIM_FLASH_MS=150 mostra anche il lampo dei refresh full
#   SEP=1 emulatore.sh ...         istanza separata (schermo :79, installazione a specchio
#                                  in $KODEV/lm-inst con plugin propri): non tocca e non
#                                  chiude le altre istanze (es. Tascabile su :77)
#
# stop: chiude KOReader come un'uscita normale (SIGTERM, fino a 30 s) e solo dopo lo
# schermo virtuale; con SEP=1 fino al 13/12/2026 lo schermo cadeva insieme a KOReader e le
# statistiche e i sidecar della sessione andavano persi. Per sicurezza, con dati veri (copia
# del Kindle) si può anche uscire dal menu di KOReader › Esci prima di stop.
#
# Profilo separato ($KO_HOME_LM): Apple Books Experience 2.x, TachiKindle e kindlemtp
# disattivati; Tascabile resta attivo per provare l'integrazione. Con SEP=1 SimpleUI non
# si collega più (dalla 4.10.26 LibriMela non lo considera, D89); senza SEP i plugin
# condivisi vengono da $KODEV/link-plugins.sh, che questo script non cambia.
# Il profilo del Kindle e gli altri profili dell'emulatore non vengono toccati.
set -u
source "$HOME/koreader-dev/env.sh"
REPO="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
# SEP=1: separate instance. A mirror of the emulator's KOReader install in $INST
# with its own plugins folder (the shared links in koreader/plugins are not
# touched), its own X display (:79), profile and output; `stop` closes only the
# process started here (saved PID), never other KOReader instances (e.g. the
# Tascabile emulator on :77).
SEP="${SEP:-0}"
if [ "$SEP" = 1 ]; then
    INST="${INST:-$KODEV/lm-inst}"
    OUT="${OUT:-$INST/out}"
    KO_HOME_LM="${KO_HOME_LM:-$INST/ko_home}"
    KINDLE_US="${KINDLE_US:-$INST/kindle_us}"
    DISP="${DISP:-:79}"
    PLUGDST="$INST/koreader/plugins"
else
    PLUGDST="$KOREADER/plugins"
fi
OUT="${OUT:-$KODEV/out/librimela}"
SHOTS="${SHOTS:-}"
# KOReader on the Colorsoft: "framebuffer resolution: { h = 1696, w = 1272 }" (crash.log)
W=${W:-1272} H=${H:-1696} DPI=${DPI:-300}  # Paperwhite 5: W=1236 H=1648
KO_HOME_LM="${KO_HOME_LM:-$KODEV/ko_home_librimela}"
BOOKS="${BOOKS:-$KODEV/books_librimela}"
DISP="${DISP:-:78}"
# copy of the Kindle: /mnt/us becomes $KINDLE_US (koreader = data folder, Books)
KINDLE_US="${KINDLE_US:-$KODEV/kindle_us}"
if [ "${KINDLE:-0}" = 1 ]; then
    KO_HOME_LM="$KINDLE_US/koreader"
    BOOKS="$KINDLE_US/Books"
fi
mkdir -p "$OUT"

# SEP=1: mirror install (links to the emulator's files), plugins folder of its own
inst_tree() {
    local src dst="$INST/koreader" e n
    src="$(ls -d "$KOREADER"/koreader-emulator-*/koreader 2>/dev/null | head -1)"
    [ -d "$src" ] || { echo "manca l'emulatore compilato in $KOREADER"; exit 1; }
    mkdir -p "$dst/plugins"
    for e in "$src"/*; do
        n="$(basename "$e")"
        [ "$n" = plugins ] && continue
        [ -e "$dst/$n" ] || [ -L "$dst/$n" ] || ln -s "$(readlink -f "$e")" "$dst/$n"
    done
    for e in "$KOREADER"/plugins/*.koplugin; do
        n="$(basename "$e")"
        case "$n" in librimela.koplugin|simpleui.koplugin|tascabile.koplugin) continue ;; esac
        [ -e "$dst/plugins/$n" ] || ln -s "$(readlink -f "$e")" "$dst/plugins/$n"
    done
    for n in tascabile; do
        [ -e "$dst/plugins/$n.koplugin" ] || [ ! -d "$PLUGINS_DIR/$n.koplugin" ] ||
            ln -s "$PLUGINS_DIR/$n.koplugin" "$dst/plugins/$n.koplugin"
    done
}

sync_plugin() {
    local lm="$PLUGINS_DIR/librimela.koplugin"
    if [ "$SEP" = 1 ]; then inst_tree; lm="$PLUGDST/librimela.koplugin"; fi
    mkdir -p "$lm" "$KODEV/librimela_fonts" "$KO_HOME_LM/styletweaks"
    rsync -a --delete "$REPO/src/koreader/plugins/librimela.koplugin/" "$lm/"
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
    [ "$SEP" = 1 ] || "$KODEV/link-plugins.sh" >/dev/null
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
    kindle_plugin_paths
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

# the Kindle's own Tascabile instead of the development copy
kindle_plugins() {
    local p
    for p in tascabile; do
        [ -d "$KINDLE_US/koreader/plugins/$p.koplugin" ] && ln -sfn "$KINDLE_US/koreader/plugins/$p.koplugin" "$PLUGDST/$p.koplugin"
    done
}

# One plugins folder only (16/12/2026). When its data folder is not its install folder,
# KOReader also scans <data folder>/plugins and remembers it in extra_plugin_paths (on the
# Kindle the two are the same folder, so it never does). With the Kindle copy as KO_HOME,
# every plugin was loaded twice: from the emulator (LibriMela of this repository, the
# built-in ones, the Tascabile linked by kindle_plugins) and from the copy (the Kindle's
# LibriMela, Tascabile and built-in ones). An empty list keeps the install's folder only.
kindle_plugin_paths() {
    local s="$KINDLE_US/koreader/settings.reader.lua" tmp
    [ -e "$s" ] || return 0
    tmp="$(mktemp)"
    awk '
        skip { if ($0 ~ /^    \},?$/) skip = 0; next }
        /^    \["extra_plugin_paths"\] = / { if ($0 ~ /\{$/) skip = 1; next }
        { print }
        /^return \{$/ && !done { print "    [\"extra_plugin_paths\"] = {},"; done = 1 }
    ' "$s" > "$tmp" && cat "$tmp" > "$s"
    rm -f "$tmp"
}

x() { DISPLAY=$DISP "$@"; }

case "${1:-}" in
    sync) sync_plugin ;;
    start)
        [ "${NOSYNC:-0}" = 1 ] || sync_plugin
        if [ "${KINDLE:-0}" = 1 ]; then
            [ -e "$KO_HOME_LM/settings.reader.lua" ] || { echo "prima: emulatore.sh kindle DIR"; exit 1; }
            kindle_plugins; kindle_plugin_paths; kindle_rev
        else
            profile
        fi
        if [ "$SEP" = 1 ]; then
            [ -e "$OUT/xvfb.pid" ] && kill "$(cat "$OUT/xvfb.pid")" 2>/dev/null
        else
            pkill -f "Xvfb $DISP" 2>/dev/null
        fi
        sleep 0.5
        Xvfb $DISP -screen 0 ${W}x${H}x24 -nolisten tcp >/dev/null 2>&1 &
        echo $! > "$OUT/xvfb.pid"
        sleep 1
        unset WAYLAND_DISPLAY
        export SDL_VIDEO_DRIVER=x11 DISPLAY=$DISP KO_HOME="$KO_HOME_LM"
        # Colorsoft simulation (development only): LuaJIT runs boot.lua before reader.lua
        if [ "${COLORSOFT_SIM:-0}" = 1 ]; then
            export COLORSOFT_SIM LUA_INIT=@"$REPO/tools/colorsoft_sim/boot.lua"
        else
            unset LUA_INIT
        fi
        echo "emulatore avviato (log: $OUT/emulator.log)"
        if [ "$SEP" = 1 ]; then
            # same loop as `kodev run` (exit code 85 = restart), from the mirror install
            cd "$INST/koreader" || exit 1
            echo $$ > "$OUT/ko.pid"
            export EMULATE_READER_W=$W EMULATE_READER_H=$H EMULATE_READER_DPI=$DPI
            exec bash -c 'while true; do code=0; ./luajit reader.lua -d "$@" || code=$?; [ $code -eq 85 ] || exit $code; set --; done' \
                _ "$(readlink -f "${2:-$BOOKS}")" > "$OUT/emulator.log" 2>&1 < /dev/null
        fi
        cd "$KOREADER" || exit 1
        exec ./kodev run -b -W $W -H $H -D $DPI "${2:-$BOOKS}" > "$OUT/emulator.log" 2>&1 < /dev/null
        ;;
    stop)
        # 13/12/2026 (request of the analysis session): rows of the statistics before and
        # after, and whether KOReader quit by itself (its log says «Tearing down UIManager»);
        # a forced stop is said, as it loses the session's statistics and sidecars.
        STATS="$KO_HOME_LM/settings/statistics.sqlite3"
        stats_rows() {
            [ -e "$STATS" ] || { echo "-"; return; }
            python3 -I -c 'import sqlite3,sys
c=sqlite3.connect("file:"+sys.argv[1]+"?mode=ro",uri=True)
print(c.execute("select count(*) from page_stat_data").fetchone()[0])' "$STATS" 2>/dev/null || echo "?"
        }
        stop_report() {
            local after clean=no
            after="$(stats_rows)"
            grep -aq "Tearing down UIManager" "$OUT/emulator.log" 2>/dev/null && clean=sì
            echo "statistiche: $rows_before → $after righe; uscita pulita di KOReader: $clean"
        }
        rows_before="$(stats_rows)"
        # KOReader turns SIGTERM into a normal quit and then writes history.lua,
        # settings and sidecars: wait for it before killing anything else
        # (killing it or the X server mid-write left a 0-byte history.lua, 06/12/2026)
        # and keep a copy: if history.lua still ends up empty, the copy goes back
        H="$KO_HOME_LM/history.lua"
        [ -s "$H" ] && cp "$H" "$OUT/history.lua.before-stop"
        if [ "$SEP" = 1 ]; then
            # 13/12/2026: Xvfb is a child of the same process (started before the exec),
            # so `pkill -TERM -P` used to stop the X server together with KOReader, which
            # then died on «XIO: fatal IO error» without saving statistics and sidecars.
            # Now only KOReader gets the TERM; the X server goes after KOReader has quit.
            p="$(cat "$OUT/ko.pid" 2>/dev/null)"
            xp="$(cat "$OUT/xvfb.pid" 2>/dev/null)"
            if [ -n "$p" ]; then
                for k in $(pgrep -P "$p" -f "reader.lua"); do kill -TERM "$k" 2>/dev/null; done
                for _ in $(seq 1 60); do kill -0 "$p" 2>/dev/null || break; sleep 0.5; done
                kill -0 "$p" 2>/dev/null && echo "KOReader non si è chiuso in 30 s: fermato a forza (statistiche e sidecar della sessione possono mancare)"
                for k in $(pgrep -P "$p" | grep -vx "${xp:-x}"); do kill -KILL "$k" 2>/dev/null; done
                kill -KILL "$p" 2>/dev/null
            fi
            [ -n "$xp" ] && kill "$xp" 2>/dev/null
            rm -f "$OUT/ko.pid"
            if [ -e "$H" ] && [ ! -s "$H" ] && [ -s "$OUT/history.lua.before-stop" ]; then
                cp "$OUT/history.lua.before-stop" "$H"; echo "history.lua vuoto: ripristinato dalla copia"
            fi
            stop_report
            exit 0
        fi
        # only the KOReader of this profile (KO_HOME in its environment): other sessions'
        # emulators keep running
        own_ko() {
            local q
            for q in $(pgrep -f "luajit.*reader"); do
                tr '\0' '\n' < "/proc/$q/environ" 2>/dev/null | grep -qx "KO_HOME=$KO_HOME_LM" && echo "$q"
            done
        }
        for q in $(own_ko); do kill -TERM "$q" 2>/dev/null; done
        for _ in $(seq 1 60); do
            [ -z "$(own_ko)" ] && break
            sleep 0.5
        done
        if [ -n "$(own_ko)" ]; then
            echo "KOReader non si è chiuso in 30 s: fermato a forza (statistiche e sidecar della sessione possono mancare)"
            for q in $(own_ko); do kill -KILL "$q" 2>/dev/null; done
        fi
        [ -e "$OUT/xvfb.pid" ] && kill "$(cat "$OUT/xvfb.pid")" 2>/dev/null
        pkill -f "Xvfb $DISP" 2>/dev/null
        if [ -e "$H" ] && [ ! -s "$H" ] && [ -s "$OUT/history.lua.before-stop" ]; then
            cp "$OUT/history.lua.before-stop" "$H"; echo "history.lua vuoto: ripristinato dalla copia"
        fi
        stop_report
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
        name="$2"
        case "${3:-}" in
            --colorsoft|--colorsoft=*)
                fam="${3#--colorsoft}"; fam="${fam#=}"; fam="${fam:-normale}"
                lj="$(ls -d "$KOREADER"/koreader-emulator-*/koreader/luajit 2>/dev/null | head -1)"
                sz="$(identify -format '%w %h' "$OUT/$2.png")"
                convert "$OUT/$2.png" -depth 8 "rgb:$OUT/.cs-in.rgb" &&
                    "$lj" "$REPO/tools/colorsoft_sim/shot.lua" "$OUT/.cs-in.rgb" "$OUT/.cs-out.rgb" $sz "$fam" ${CS_BENCH:+bench} &&
                    convert -size "${sz% *}x${sz#* }" -depth 8 "rgb:$OUT/.cs-out.rgb" "$OUT/$2-colorsoft.png"
                rm -f "$OUT/.cs-in.rgb" "$OUT/.cs-out.rgb"
                name="$2-colorsoft" ;;
        esac
        # resize on the Linux side, then copy: ImageMagick writing straight to /mnt/c can time out
        if [ -n "$SHOTS" ]; then convert "$OUT/$name.png" -resize 50% "/tmp/emu-$name.png" && cp "/tmp/emu-$name.png" "$SHOTS/"; fi
        echo "$OUT/$name.png" ;;
    log) tail -n "${2:-40}" "$OUT/emulator.log" ;;
    errors) grep -nE 'ERROR|stack traceback|attempt to (index|call|compare|perform|concatenate)|\.lua:[0-9]+: ' "$OUT/emulator.log" || echo "(nessun errore)" ;;
    *) sed -n '2,30p' "$0"; exit 64 ;;
esac
