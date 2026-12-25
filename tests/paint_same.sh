#!/bin/sh
# Runs inside the private session of "make paint-same": tests/paint_same.fsc
# against one server and compositor. Prints one line for each step.
# Arguments: nested or two, and shadow and blur of the profile, or "none".
work=/work/build
mode=$1
echo "v2 backdrop=slate shadow=$2 shadow_alpha=115 fade_ms=0 move_ms=0 blur=$3 reduced_motion=0" > /tmp/profile
host=-
if [ "$mode" = nested ]; then
    Xvfb :90 -screen 0 1000x620x24 -nolisten tcp -ac > /tmp/host.log 2>&1 &
    host=:90
    sleep 1
    DISPLAY=:90 $work/lopix-server :91 --nested --software --refresh 60 --width 1000 --height 620 \
        --auth-out /tmp/auth > /tmp/server.log 2>&1 & server=$!
    set -- "$@" 1000 620
else
    $work/lopix-server :91 --headless --software --output "eDP-1,640x480+0+0,300x200" --output "HDMI-1,600x620+640+0,300x300" \
        --auth-out /tmp/auth > /tmp/server.log 2>&1 & server=$!
    set -- "$@" 1240 620
fi
sleep 1
export DISPLAY=:91 XAUTHORITY=/tmp/auth
if [ "$2" != none ]; then
    $work/lopix-composite --stats --backend xrender --profile /tmp/profile > /tmp/composite.log 2>&1 & painter=$!
    sleep 1
fi
timeout 100 $work/test-paint_same "$4" "$5" "$host" 3000; result=$?
if [ -n "$painter" ]; then kill $painter; wait $painter || { echo "the compositor failed"; cat /tmp/composite.log; result=1; }; tail -1 /tmp/composite.log | sed 's/^/moving: /'; fi
kill $server; wait $server || { echo "the server failed"; cat /tmp/server.log; result=1; }
exit $result
