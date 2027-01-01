# Use fake procfs entries only. No actual signal is ever sent.
set -eu
pidof() { case "$1" in awesome) echo "101 102";; volumd) echo "103";; esac; }
kill() { calls="$calls $1:$2"; }
cat() {
    case "$1" in
        /proc/101/stat) echo "101 (awesome) S $fields 333" ;;
        /proc/102/stat) echo "102 (awesome) T $fields 444" ;;
        /proc/103/stat) echo "103 (volumd) R $fields $birth" ;;
        *) return 1 ;;
    esac
}
fields="1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18"
calls=
birth=555
pause_service awesome
pause_service volumd
resume_services
resume_services
[ "$calls" = " -STOP:101 -STOP:103 -CONT:103 -CONT:101" ]
calls=
pause_service volumd
birth=666
resume_services
[ "$calls" = " -STOP:103" ]
echo "PASS: service ownership, original stops, PID reuse and repeat cleanup"
calls=
sleep() { :; }
same_child() { [ "$birth" = "555" ]; }
child=999
birth=555
stop_reader
[ "$calls" = " -TERM:999 -KILL:999" ]
child=999
birth=444
stop_reader
[ "$calls" = " -TERM:999 -KILL:999" ]
echo "PASS: bounded reader shutdown and child identity"

lipc-set-prop() {
    [ "$1" = com.lab126.appmgrd ] && [ "$2" = start ] || exit 1
    returned=$3
}
pidof() { [ "$1" = KPPMainApp ] && [ "$running" = yes ]; }
running=no
go_home
[ "$returned" = 'app://com.lab126.booklet.home' ]
running=yes
go_home
[ "$returned" = 'app://com.lab126.KPPMainApp/?view=KPP_HOME' ]
running=no
touch fake-kpp.conf
returned=
go_home
[ "$returned" = 'app://com.lab126.KPPMainApp/?view=KPP_HOME' ]
echo 'PASS: native Java home, running KPP and installed KPP'
