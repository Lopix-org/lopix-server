#!/bin/sh
# Runs inside the private session of "make paint-cost". Counts per frame of
# lopix-composite what the probe build of the server draws.
# Arguments: blur of the profile, then the cases.
blur=$1
shift
work=/work/build
echo "v2 backdrop=basic shadow=18 shadow_alpha=115 fade_ms=0 move_ms=0 blur=$blur reduced_motion=0" > /tmp/profile

one() { # width height scale window action
    Xvfb :90 -screen 0 "$1x$2x24" -nolisten tcp -ac > /tmp/host.log 2>&1 & host=$!
    sleep 1
    DISPLAY=:90 $work/lopix-server-probe :91 --nested --software --refresh 60 --width "$1" --height "$2" \
        --auth-out /tmp/auth > /tmp/server.log 2>&1 & server=$!
    sleep 1
    export DISPLAY=:91 XAUTHORITY=/tmp/auth
    $work/lopix-composite --backend xrender --profile /tmp/profile > /tmp/composite.log 2>&1 & painter=$!
    sleep 1
    timeout 60 $work/test-paint_cost "$1" "$2" "$3" "$4" "$5" 180; result=$?
    kill $painter; wait $painter
    kill $server; wait $server
    kill $host; wait $host
    if [ $result != 0 ]; then echo "paint-cost: the client failed"; cat /tmp/server.log /tmp/composite.log; return 1; fi
    echo
    echo "$1x$2 $4 $5, blur $blur"
    # The second report covers the steps. GetInputFocus (43) is the XSync that
    # ends each frame of the compositor.
    awk '$2 == "whole" { n++ }
        n != 2 { next }
        $2 == "whole" { wall = $4; cpu = $5; next }
        $2 == "op" { ops[$3] = $4; ns[$3] = $6; all += $6; next }
        $2 != "end" { names[++rows] = $2; count[rows] = $3; pixels[rows] = $4; time[rows] = $5 }
        END {
            frames = ops[43]
            if (frames < 1) { print "no frame"; exit 1 }
            printf "frames/s %.0f, server CPU %.2f ms a frame, all requests %.2f ms\n", frames * 1e9 / wall, cpu / frames / 1e6, all / frames / 1e6
            printf "%-12s %9s %9s %9s\n", "a frame", "count", "Mpixel", "ms"
            for (i = 1; i <= rows; i++) if (count[i]) printf "%-12s %9.2f %9.3f %9.3f\n", names[i], count[i] / frames, pixels[i] / frames / 1e6, time[i] / frames / 1e6
            for (key in ops) if (ops[key] >= frames / 2) {
                id = key + 0
                if (id < 256) name = "core " id; else name = "ext " int((id - 256) / 64) + 128 "." (id - 256) % 64
                printf "%-12s %9.2f %9s %9.3f\n", name, ops[id] / frames, "", ns[id] / frames / 1e6
            }
        }' /tmp/server.log
}

# "1920 1080 1" runs all four windows and actions, "1920 1080 1 glass move" one.
for shape in "$@"; do
    # shellcheck disable=SC2086
    set -- $shape
    for window in ${4:-plain glass}; do
        for action in ${5:-move scroll}; do one "$1" "$2" "$3" $window $action || exit 1; done
    done
done
