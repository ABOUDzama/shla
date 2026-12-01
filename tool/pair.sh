#!/bin/bash
# usage: tool/pair.sh <abbr>  -> runs host then guest live tests, logs in /tmp/host_<abbr>.log /tmp/guest_<abbr>.log
export PATH=/home/sandbox/sdk/flutter/bin:$PATH
cd /home/sandbox/work/shla
a=$1
rm -f /tmp/host_$a.log /tmp/guest_$a.log
(timeout 330 flutter test test/e2e_live/host_${a}_live_test.dart > /tmp/host_$a.log 2>&1 &)
for i in $(seq 1 80); do grep -q "+0: HOST" /tmp/host_$a.log && break; sleep 1; done
(timeout 330 flutter test test/e2e_live/guest_${a}_live_test.dart > /tmp/guest_$a.log 2>&1 &)
