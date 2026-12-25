#!/bin/sh
# Runs inside the private session of "make compare": the client of
# tests/compare.fsc on each server in turn, and the medians of all rounds as a
# table.
# Arguments: rounds, three processors (server, client, others), text in the case.
rounds=$1
shift
work=/work/build
read -r on_server on_client on_other <<EOF
$1
EOF
part=$2
echo "v2 backdrop=basic shadow=18 shadow_alpha=115 fade_ms=0 move_ms=0 blur=0 reduced_motion=0" > /tmp/profile
mkdir /tmp/results

wait_for() { # file text
    n=0
    until grep -q "$2" "$1" 2>/dev/null; do
        n=$((n + 1)); [ $n -lt 200 ] || { echo "compare: no \"$2\" in $1"; cat "$1"; return 1; }
        sleep 0.05
    done
}

one() { # server way
    export DISPLAY=:77 XAUTHORITY=/tmp/auth
    if [ "$1" = xvfb ]; then
        taskset -c "$on_server" Xvfb :77 -screen 0 1920x1080x24 -nolisten tcp -ac > /tmp/server.log 2>&1 & server=$!
    else
        taskset -c "$on_server" $work/"$1" :77 --headless --software --width 1920 --height 1080 \
            --auth-out /tmp/auth > /tmp/server.log 2>&1 & server=$!
    fi
    n=0
    until [ -S /tmp/.X11-unix/X77 ] || [ $n = 200 ]; do n=$((n + 1)); sleep 0.05; done
    sleep 0.3
    cases=some
    beside=
    case $2 in
        alone) cases=all ;;
        busy) taskset -c "$on_other" $work/test-compare busy > /tmp/beside.log 2>&1 & beside=$!; wait_for /tmp/beside.log busy || return 1 ;;
        composite) taskset -c "$on_other" $work/lopix-composite --stats --backend xrender --profile /tmp/profile > /tmp/beside.log 2>&1 & beside=$!; wait_for /tmp/beside.log ready || return 1 ;;
    esac
    taskset -c "$on_client" timeout 60 $work/test-compare $server $cases ${part:+"$part"} > /tmp/out; result=$?
    if [ -n "$beside" ]; then
        # It has to live until the end, or this was another measurement.
        kill "$beside" 2>/dev/null || { echo "compare: the program beside it ended"; cat /tmp/beside.log; result=1; }
        wait "$beside"; [ -z "$COMPARE_LOG" ] || cat /tmp/beside.log
    fi
    kill $server; wait $server
    rm -f /tmp/.X11-unix/X77 /tmp/.X77-lock
    [ $result = 0 ] || { echo "compare: $1 $2 failed"; tail -5 /tmp/server.log; return 1; }
    sed "s/^/$2	$1	/" /tmp/out >> /tmp/results/all
}

servers="lopix-server xvfb"
[ ! -e $work/old-server ] || servers="old-server $servers"
for round in $(seq "$rounds"); do
    for way in ${COMPARE_WAYS:-alone busy composite}; do for server in $servers; do one $server "$way" || exit 1; done; done
done

# Lines: way, server, case, microseconds, microseconds of the server.
sort -t "	" -k1,1 -k2,2 -k3,3 -k4,4n /tmp/results/all > /tmp/results/time
sort -t "	" -k1,1 -k2,2 -k3,3 -k5,5n /tmp/results/all > /tmp/results/used
awk -F "\t" -v rounds="$rounds" -v servers="$servers" '
    FNR == 1 { file++ }
    { key = $1 FS $2 FS $3 }
    file < 3 { n[file, key]++; if (n[file, key] == int((rounds + 1) / 2)) { if (file == 1) time[key] = $4; else used[key] = $5 }; next }
    !(($1, $3) in seen) { seen[$1, $3] = 1; ways[++rows] = $1; names[rows] = $3 }
    END {
        count = split(servers, list, " ")
        split("old-server lopix-server xvfb", id, " "); split("Before|Now|Xvfb", title, "|")
        for (i in id) label[id[i]] = title[i]
        for (r = 1; r <= rows; r++) {
            if (ways[r] != way) {
                way = ways[r]
                printf "\nMicroseconds of a request, %s, and in brackets the processor time of the server\n\n| |", way
                for (s = 1; s <= count; s++) printf " %s |", label[list[s]]
                printf " Now/Xvfb |\n|---|"
                for (s = 0; s <= count; s++) printf "---|"
                printf "\n"
            }
            printf "| %s |", names[r]
            for (s = 1; s <= count; s++) { key = way FS list[s] FS names[r]; printf " %.2f (%.2f) |", time[key], used[key] }
            b = time[way FS "xvfb" FS names[r]]
            printf " %.2f |\n", b ? time[way FS "lopix-server" FS names[r]] / b : 0
        }
    }' /tmp/results/time /tmp/results/used /tmp/results/all
