#!/bin/sh
# Usage: scripts/try.sh [delay-seconds]
# Counts down, shows the notice, then logs which app is in front until the notice closes.
# Use it to check focus stealing, Do Not Disturb, and screen sharing (docs/manual-test.md).
set -eu
cd "$(dirname "$0")/.."
DELAY=${1:-5}
make -s build/meonsan

front() { lsappinfo info -only name "$(lsappinfo front)" | sed -n '1s/^"\([^"]*\)".*/\1/p'; }

i=$DELAY
while [ "$i" -gt 0 ]; do printf '\r%2ds 뒤에 알림을 띄웁니다. 테스트할 앱으로 가세요.' "$i"; sleep 1; i=$((i - 1)); done
before=$(front)
printf '\n[0.0s] 알림 직전 앞에 있던 앱: %s\n' "$before"
build/meonsan assets/icon.png

last=$before
t=0
while [ "$t" -le 240 ]; do   # 24 s in 0.1 s steps
  now=$(front)
  if [ "$now" != "$last" ]; then
    printf '[%d.%ds] 앞에 있는 앱: %s\n' $((t / 10)) $((t % 10)) "$now"
    last=$now
  fi
  sleep 0.1
  t=$((t + 1))
done

if [ "$last" = "$before" ]; then
  echo "결과: 포커스가 $before(으)로 돌아왔습니다."
else
  echo "결과: 포커스가 $before(으)로 돌아오지 않았습니다. 지금 앞에 있는 앱: $last"
fi
