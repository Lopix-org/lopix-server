#!/bin/sh
# Runs inside the private session of "make storage-live": tests/storage_live.fsc on
# this server and on Xvfb. Both have to be right, and to have the same pictures also
# before the client draws again.
work=/work/build
run() { # name command...
    out=$1; shift
    "$@" > /tmp/server.log 2>&1 & server=$!
    n=0
    until [ -S /tmp/.X11-unix/X77 ] || [ $n = 200 ]; do n=$((n + 1)); sleep 0.05; done
    sleep 0.2
    DISPLAY=:77 XAUTHORITY=/tmp/auth timeout 30 $work/test-storage_live > /tmp/$out 2>&1; result=$?
    kill $server; wait $server
    rm -f /tmp/.X11-unix/X77 /tmp/.X77-lock /tmp/auth
    [ $result = 0 ] || { echo "storage-live: on $out"; cat /tmp/$out; }
    return $result
}
bad=0
run lopix $work/lopix-server :77 --headless --software --width 640 --height 480 --auth-out /tmp/auth || bad=1
grep '^=' /tmp/lopix > /tmp/lopix.sums
for way in vulkan gles; do
    run $way $work/lopix-server :77 --headless --software --renderer=$way --width 640 --height 480 --auth-out /tmp/auth || bad=1
    grep '^=' /tmp/$way | cmp -s - /tmp/lopix.sums || { echo "storage-live: other pictures with $way"; bad=1; }
done
run xvfb Xvfb :77 -screen 0 640x480x24 -nolisten tcp -ac || bad=1
grep '^=' /tmp/lopix > /tmp/a; grep '^=' /tmp/xvfb > /tmp/b
cmp -s /tmp/a /tmp/b || { echo "storage-live: other pictures than Xvfb"; diff /tmp/a /tmp/b; bad=1; }
tail -1 /tmp/lopix
exit $bad
