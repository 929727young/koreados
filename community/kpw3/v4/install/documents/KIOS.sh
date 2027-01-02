#!/bin/sh
# Name: KOReadOS 测试中
# Author: koreados
# DontUseFBInk
set -eu
# Protect live storage and the framebuffer. Only resume processes we stopped.
held_services=
service_stat() {
    vline=$(cat "/proc/$1/stat" 2>/dev/null) || return 1
    vname=$2
    set -- $vline
    [ "$#" -ge 22 ] && [ "$2" = "($vname)" ] || return 1
    vstate=$3
    vbirth=${22}
}
pause_service() {
    for vpid in $(pidof "$1" 2>/dev/null || :); do
        case "$vpid" in ''|*[!0-9]*|0|1) continue ;; esac
        service_stat "$vpid" "$1" || return 1
        case "$vstate" in T|t) continue ;; R|S) ;; *) return 1 ;; esac
        previous=$held_services
        held_services="$1:$vpid:$vbirth $held_services"
        if ! kill -STOP "$vpid"; then held_services=$previous;return 1;fi
        case "$1" in
            volumd) export VOLUMD_STOPPED=yes ;;
            awesome) export AWESOME_STOPPED=yes ;;
        esac
    done
    return 0
}
resume_services() {
    for vpair in $held_services; do
        vservice=${vpair%%:*}
        vpair=${vpair#*:}
        vpid=${vpair%:*}
        service_stat "$vpid" "$vservice" || continue
        [ "$vbirth" = "${vpair#*:}" ] || continue
        kill -CONT "$vpid" || :
    done
    held_services=
}
# Return to the native home screen. Firmware >= 5.15 uses the KPP home app;
# older firmware (e.g. PW3 5.13.x) keeps home inside the Java framework.
home_uri() {
    if [ -f /etc/upstart/kppmainapp.conf ] || pidof KPPMainApp >/dev/null 2>&1; then
        printf '%s' 'app://com.lab126.KPPMainApp/?view=KPP_HOME'
    else
        printf '%s' 'app://com.lab126.booklet.home'
    fi
}
go_home() {
    lipc-set-prop com.lab126.appmgrd start "$(home_uri)" || :
}

# The parent must reach resume_services even when the reader is blocked on I/O.
stop_reader() {
    [ -n "$child" ] || return 0
    if [ -n "${birth:-}" ] && same_child; then
        kill -TERM "$child" 2>/dev/null || :
        sleep 2 || :
        if same_child; then kill -KILL "$child" 2>/dev/null || :; fi
    fi
    child=
}

unset LD_PRELOAD KPPMOD_FRAMEWORK_PRELOAD LD_LIBRARY_PATH
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
cd /mnt/us
lab=/mnt/us/KIOS/reader-v4
book=""
art=""
fail() {
    echo "koreados: $1" >&2
    eips 2 8 "koreados: $1" 2>/dev/null || :
    exit 1
}
[ -x /mnt/us/koreader/luajit ] && [ -f /mnt/us/koreader/reader.lua ] || fail "KOReader required"
[ ! -f /var/local/system/userpasswdenabled ] || fail "Device passcode not supported"
for f in "$lab/compat.lua" "$lab/viewport.lua" "$lab/reader70.lua" "$lab/desk69.lua" "$lab/engine.lua" "$lab/links82.lua" "$lab/ahead83.lua" "$lab/quick83.lua" "$lab/stats84.lua" "$lab/dashboard84.lua" "$lab/calendar90.lua" "$lab/catalog90.lua" "$lab/covers91.lua" "$lab/maintenance91.lua" "$lab/bookmarks65.lua" "$lab/shot65.lua" "$lab/runtime914.lua" /mnt/us/KIOS/fonts/LXGWWenKai-Regular.ttf /mnt/us/KIOS/BookArt/shelf; do
    [ -s "$f" ] || fail "Copy the complete KIOS folder"
done
mkdir -p /mnt/us/book || fail "Cannot create book folder"
if ! pidof reader.lua >/dev/null 2>&1; then
    umask 077
    [ -f "$lab/desk69.lua" ] || exit 1
    lock=/var/tmp/pw6lab-reader.lock
    if mkdir "$lock" 2>/dev/null; then
        handoff=no
        wm=
        pillow=
        vm=
        child=
        fb_dump=/var/tmp/pw6lab-fb.dump
        pw_log="$lab/reader.log"
        pw_held=
        pw_stat() {
            pw_line=$(cat "/proc/$1/stat" 2>/dev/null) || return 1
            set -- $pw_line
            [ "$#" -ge 22 ] && [ "$2" = '(KPPMainApp)' ] || return 1
            pw_state=$3
            pw_birth=${22}
        }
        pw_pause_shelf() {
            [ ! -e /mnt/us/KIOS/KEEP_NATIVE_AWAKE ] || return 0
            for pw_pid in $(pidof KPPMainApp 2>/dev/null || :); do
                case "$pw_pid" in ''|*[!0-9]*|0|1) continue ;; esac
                pw_stat "$pw_pid" || continue
                case "$pw_state" in R|S) ;; *) continue ;; esac
                pw_prev=$pw_held
                pw_held="$pw_held $pw_pid:$pw_birth"
                if kill -STOP "$pw_pid" 2>/dev/null; then
                    echo "[power] paused KPPMainApp $pw_pid" >> "$pw_log" 2>/dev/null || :
                else
                    pw_held=$pw_prev
                fi
            done
            return 0
        }
        pw_resume_shelf() {
            for pw_pair in $pw_held; do
                pw_pid=${pw_pair%:*}
                pw_stat "$pw_pid" || continue
                [ "$pw_birth" = "${pw_pair#*:}" ] || continue
                if kill -CONT "$pw_pid" 2>/dev/null; then
                    echo "[power] resumed KPPMainApp $pw_pid" >> "$pw_log" 2>/dev/null || :
                fi
            done
            pw_held=
            if ! pidof KPPMainApp >/dev/null 2>&1 \
               && [ -f /etc/upstart/kppmainapp.conf ] \
               && command -v initctl >/dev/null 2>&1; then
                initctl start kppmainapp >/dev/null 2>&1 || :
                pw_wait=0
                while ! pidof KPPMainApp >/dev/null 2>&1 && [ "$pw_wait" -lt 6 ]; do
                    pw_wait=$((pw_wait+1))
                    sleep 1
                done
            fi
            return 0
        }
        restore_v4() {
            trap - EXIT
            trap '' HUP INT TERM
            stop_reader

            rm -f "$lock/transfer.json" "$lock/transfer.new"
            rm -f "$lock/transfer" "$lock/book" "$lock/url"
            resume_services
            if [ -f "$fb_dump" ]; then
                cat "$fb_dump" > /dev/fb0 2>/dev/null || :
                rm -f "$fb_dump"
            fi
            if [ -n "$pillow" ]; then
                lipc-set-prop com.lab126.pillow disableEnablePillow enable || :
                pw_resume_shelf
                if [ "$handoff" = no ]; then
                    if command -v usleep >/dev/null 2>&1; then usleep 120000 2>/dev/null || :; fi
                    go_home
                fi
            else
                pw_resume_shelf
            fi
            rm -f "$lock/reader.lua" "$lock/ready70"
            rmdir "$lock" 2>/dev/null || :
            trap - HUP INT TERM
        }
        trap restore_v4 EXIT
        trap 'exit 1' HUP INT TERM
        export KOREADER_DIR=/mnt/us/koreader
        export LC_ALL=en_US.UTF-8
        export STOP_FRAMEWORK=no
        export PW6_CACHE="$lab/cache"
        mkdir -p "$PW6_CACHE" "$lab/books"
        if [ -f "$lab/reader.log" ]; then
            tail -c 200000 "$lab/reader.log" > "$lab/reader.log.new" 2>/dev/null && mv -f "$lab/reader.log.new" "$lab/reader.log" || :
        fi
        printf '%s\n' '#!./luajit' > "$lock/reader.lua"
        cat "$lab/reader70.lua" >> "$lock/reader.lua"
        chmod 700 "$lock/reader.lua"
        cd "$KOREADER_DIR"
        {
            date
            echo "book=$book"
        } >> "$lab/reader.log" 2>&1
        if [ -r /dev/fb0 ]; then
            cat /dev/fb0 > "$fb_dump" 2>/dev/null || rm -f "$fb_dump"
        fi
        pw_pause_shelf
        pillow=yes
        lipc-set-prop com.lab126.pillow disableEnablePillow disable || :
        pause_service awesome || fail "Display busy"
        pause_service volumd || fail "USB storage busy"
        export PW6_ART="$art"
        export KIOS_READY="$lock/ready70"
        "$lock/reader.lua" "$lab" "$book" >> "$lab/reader.log" 2>&1 &
        child=$!
        rc=0
        birth=$(awk '{print $22}' "/proc/$child/stat" 2>/dev/null || :)
        same_child() {
            [ -n "$birth" ] && [ "$(awk '{print $22}' "/proc/$child/stat" 2>/dev/null || :)" = "$birth" ]
        }
        n=0
        while [ ! -f "$lock/ready70" ] && kill -0 "$child" 2>/dev/null; do
            if [ "$n" -ge 30 ]; then
                echo "[boot] startup timeout" >> "$lab/reader.log" || :
                exit 1
            fi
            n=$((n+1))
            sleep 1
        done
        wait "$child" || rc=$?
        child=
        unset KIOS_READY
        read -r uptime _ < /proc/uptime || uptime=unknown
        echo "reader rc=$rc uptime=$uptime" >> "$lab/reader.log" 2>&1
        # Only the explicit, confirmed power action returns 46.
        if [ "$rc" -eq 46 ]; then
            restore_v4
            if sync && /sbin/reboot; then exit 0; fi
            echo "[power] normal restart unavailable; staying in Kindle" >> "$lab/reader.log"
            exit 0
        fi
        if [ "$rc" -eq 44 ]; then
            IFS= read -r url < "$lock/url" || exit 1
            case "$url" in http://*|https://*) ;; *) exit 1 ;; esac
            target="app://com.lab126.browser#going?url=$url"
            handoff=yes
            restore_v4
            if ! lipc-set-prop com.lab126.appmgrd start "$target"; then
                echo "[desk] native launch failed $rc" >> "$lab/reader.log"
                rm -f "$lab/browser-return70"
                go_home
                exit 1
            fi
            exit 0
        fi
        if [ "$rc" -eq 42 ]; then
            IFS= read -r book < "$lock/book" || exit 1
            case "$book" in /mnt/us/book/*|/mnt/us/documents/*) [ -f "$book" ] || exit 1 ;; *) exit 1 ;; esac
            handoff=yes
            restore_v4
            unset PW6_ART PW6_CACHE AWESOME_STOPPED VOLUMD_STOPPED STOP_FRAMEWORK
            cd /mnt/us
            code=0
            PW_HOME_FAST_DAEMONS=1 /bin/sh /mnt/us/koreader/koreader.sh --asap "$book" || code=$?
            go_home
            exit "$code"
        fi
        exit "$rc"
    fi
fi

fail "Reader busy or locked"
