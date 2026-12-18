#!/bin/sh
# Install:   curl -fsSL https://raw.githubusercontent.com/plzfday/meonsan/main/install.sh | sh
# Interval:  curl -fsSL ... | MEONSAN_INTERVAL=1800 sh
# Uninstall: curl -fsSL ... | sh -s -- --uninstall
set -eu

LABEL=com.meonsan
BIN="$HOME/.local/bin/meonsan"
ICON="$HOME/.local/share/meonsan/icon.png"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"
RELEASE=https://github.com/plzfday/meonsan/releases/latest/download
INTERVAL="${MEONSAN_INTERVAL:-1200}"

if [ "${1:-}" = --uninstall ]; then
  launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  rm -f "$PLIST" "$BIN"
  rm -rf "$(dirname "$ICON")"
  echo "먼산을 제거했습니다."
  exit 0
fi

if [ "$(uname -s)" != Darwin ] || [ "$(uname -m)" != arm64 ]; then
  echo "먼산은 Apple Silicon Mac 전용입니다." >&2
  exit 1
fi
case "$INTERVAL" in
  '' | *[!0-9]*) echo "MEONSAN_INTERVAL은 초 단위 숫자여야 합니다: $INTERVAL" >&2; exit 1 ;;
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
echo "먼산을 설치했습니다. ${INTERVAL}초마다 알림이 뜹니다."
echo "지금 바로 보기: launchctl kickstart $DOMAIN/$LABEL"
