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

# @muyujingtong, issue #1. Older Java home and KPP use different URIs.
go_home() {
    if [ -f /etc/upstart/kppmainapp.conf ] || pidof KPPMainApp >/dev/null 2>&1; then
        home_target='app://com.lab126.KPPMainApp/?view=KPP_HOME'
    else
        home_target='app://com.lab126.booklet.home'
    fi
    lipc-set-prop com.lab126.appmgrd start "$home_target" || :
}
