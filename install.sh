#!/bin/sh
# Install:   curl -fsSL https://raw.githubusercontent.com/plzfday/meonsan/main/install.sh | sh
# Interval:  curl -fsSL ... | MEONSAN_INTERVAL=1800 sh
# Language:  curl -fsSL ... | MEONSAN_LANG=en sh   (en or ko; default follows the system language)
# Uninstall: curl -fsSL ... | sh -s -- --uninstall
# Pause:     ~/.local/bin/meonsan-pause [minutes]   (default 60; "off" resumes now)
set -eu

LABEL=com.meonsan
BIN="$HOME/.local/bin/meonsan"
PAUSE_CMD="$HOME/.local/bin/meonsan-pause"
ICON="$HOME/.local/share/meonsan/icon.png"
PAUSE="$HOME/.local/share/meonsan/pause-until"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"
RELEASE=https://github.com/plzfday/meonsan/releases/latest/download
INTERVAL="${MEONSAN_INTERVAL:-1200}"

system_lang() {
  case "$(defaults read -g AppleLanguages 2>/dev/null | sed -n '2s/[^a-zA-Z-]//gp')" in
    ko*) echo ko ;;
    *) echo en ;;
  esac
}
LANG_CODE="${MEONSAN_LANG:-$(system_lang)}"
case "$LANG_CODE" in
  ko)
    HEADER='먼 산 볼 시간'
    MESSAGE='20초 동안 6m 이상 떨어진 곳을 바라보세요.
이 창은 20초 뒤에 저절로 닫힙니다.'
    ;;
  en)
    HEADER='Time to look far away'
    MESSAGE='Look at something at least 20 feet (6 m) away for 20 seconds.
This window closes by itself in 20 seconds.'
    ;;
  *) echo "MEONSAN_LANG must be en or ko: $LANG_CODE" >&2; exit 1 ;;
esac
# say <Korean> <English>
say() { if [ "$LANG_CODE" = ko ]; then echo "$1"; else echo "$2"; fi; }

if [ "${1:-}" = --uninstall ]; then
  launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  rm -f "$PLIST" "$BIN" "$PAUSE_CMD"
  rm -rf "$(dirname "$ICON")"
  say "먼산을 제거했습니다." "meonsan is uninstalled."
  exit 0
fi

if [ "$(uname -s)" != Darwin ] || [ "$(uname -m)" != arm64 ]; then
  say "먼산은 Apple Silicon Mac 전용입니다." "meonsan runs only on Apple Silicon Macs." >&2
  exit 1
fi
case "$INTERVAL" in
  '' | *[!0-9]*) say "MEONSAN_INTERVAL은 초 단위 숫자여야 합니다: $INTERVAL" "MEONSAN_INTERVAL must be a number of seconds: $INTERVAL" >&2; exit 1 ;;
esac

# fetch <local file or empty> <release asset> <destination>
fetch() {
  if [ -n "$1" ]; then cp "$1" "$3.tmp"; else curl -fsSL "$RELEASE/$2" -o "$3.tmp"; fi
  mv "$3.tmp" "$3"
}

mkdir -p "$(dirname "$BIN")" "$(dirname "$ICON")" "$(dirname "$PLIST")"
trap 'rm -f "$BIN.tmp" "$ICON.tmp"' EXIT
fetch "${MEONSAN_BIN:-}" meonsan "$BIN"
fetch "${MEONSAN_ICON:-}" icon.png "$ICON"
chmod 755 "$BIN"

cat > "$PAUSE_CMD" <<PAUSE
#!/bin/sh
# Usage: meonsan-pause [minutes]   Pause meonsan notices (default 60 minutes). They resume by themselves.
#        meonsan-pause off         Resume now.
set -eu
F='$PAUSE'
L=$LANG_CODE
say() { if [ "\$L" = ko ]; then echo "\$1"; else echo "\$2"; fi; }
M="\${1:-60}"
case "\$M" in
  off)
    rm -f "\$F"
    say "먼산 알림을 다시 켰습니다." "meonsan notices are back on." ;;
  '' | *[!0-9]*)
    say "사용법: meonsan-pause [분], 또는 meonsan-pause off" "Usage: meonsan-pause [minutes], or meonsan-pause off" >&2
    exit 1 ;;
  *)
    touch -t "\$(date -v+"\$M"M +%Y%m%d%H%M.%S)" "\$F"
    U=\$(date -r "\$F" +%H:%M)
    say "\${U}까지 먼산 알림을 끕니다. 그 뒤 저절로 다시 켜집니다." "meonsan notices are paused until \$U. They resume by themselves." ;;
esac
PAUSE
chmod 755 "$PAUSE_CMD"

cat > "$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$LABEL</string>
	<key>ProgramArguments</key>
	<array>
		<string>$BIN</string>
		<string>$ICON</string>
		<string>$HEADER</string>
		<string>$MESSAGE</string>
		<string>$PAUSE</string>
	</array>
	<key>StartInterval</key>
	<integer>$INTERVAL</integer>
	<key>ProcessType</key>
	<string>Background</string>
</dict>
</plist>
PLIST

launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
launchctl bootstrap "$DOMAIN" "$PLIST"
say "먼산을 설치했습니다. ${INTERVAL}초마다 알림이 뜹니다." "meonsan is installed. A notice appears every ${INTERVAL} s."
say "알림 언어: 한국어 (영어로 바꾸려면 MEONSAN_LANG=en 으로 다시 설치)" "Notice language: English (to use Korean, install again with MEONSAN_LANG=ko)"
say "지금 바로 보기: launchctl kickstart $DOMAIN/$LABEL" "Show a notice now: launchctl kickstart $DOMAIN/$LABEL"
say "잠시 끄기: $PAUSE_CMD [분] (기본 60분, 시간이 지나면 저절로 다시 켜짐)" "Pause: $PAUSE_CMD [minutes] (default 60; resumes by itself)"
