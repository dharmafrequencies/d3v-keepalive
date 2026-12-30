#!/bin/zsh
# Installs d3v-keepalive as a LaunchAgent for the current user.
# Usage: ./install.sh [--hours N] [--device NAME] [--level DBFS] [--ignore APPS]
set -e

HOURS=2
DEVICE="ADAM Audio D3V"
LEVEL=-50
IGNORE="Windows App"

usage() {
  print "usage: $0 [--hours N] [--device NAME] [--level DBFS] [--ignore APPS]"
  print "  --hours N      stay awake N hours after the last playback (default $HOURS)"
  print "  --device NAME  output device name as shown in Audio MIDI Setup (default \"$DEVICE\")"
  print "  --level DBFS   keep-alive tone level, negative (default $LEVEL)"
  print "  --ignore APPS  apps that do not count as playback, comma-separated (default \"$IGNORE\")"
}

while (( $# )); do
  case $1 in
    --hours)  HOURS=$2;  shift 2 ;;
    --device) DEVICE=$2; shift 2 ;;
    --level)  LEVEL=$2;  shift $(( $# > 1 ? 2 : 1 )) ;;
    --ignore) IGNORE=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) usage; exit 1 ;;
  esac
done
[[ $HOURS == <1-> ]] || { print "error: --hours must be a whole number >= 1"; exit 1 }
# negative decimal number; -0 and -0.0 are not negative
[[ $LEVEL =~ '^-([0-9]+([.][0-9]+)?|[.][0-9]+)$' && $LEVEL == *[1-9]* ]] ||
  { print -r -- "error: --level must be a negative number in dBFS, e.g. -50 (got \"$LEVEL\")"; exit 1 }

SRC=${0:A:h}
LABEL=de.dharmafrequencies.d3v-keepalive
DIR="$HOME/Library/Application Support/d3v-keepalive"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"

# stop running instances (also an earlier manual install named local.d3v-keepalive)
for l in $LABEL local.d3v-keepalive; do
  launchctl bootout "$DOMAIN/$l" 2>/dev/null || true
done
# bootout returns before the job is gone; wait (max 30 s) or bootstrap fails
for i in {1..30}; do
  launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1 || break
  sleep 1
done
rm -f "$HOME/Library/LaunchAgents/local.d3v-keepalive.plist"

mkdir -p "$DIR" "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
install -m 755 "$SRC/d3v-keepalive.zsh" "$DIR/d3v-keepalive.zsh"
install -m 644 "$SRC/play-tone.js" "$DIR/play-tone.js"
perl "$SRC/make-tone.pl" "$LEVEL" 60 "$DIR/tone.wav"

xml() { print -r -- "${${${1//&/&amp;}//</&lt;}//>/&gt;}" }

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/zsh</string>
    <string>$(xml "$DIR/d3v-keepalive.zsh")</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>IDLE_HOURS</key><string>$HOURS</string>
    <key>DEVICE</key><string>$(xml "$DEVICE")</string>
    <key>IGNORE_APPS</key><string>$(xml "$IGNORE")</string>
    <key>D3V_DIR</key><string>$(xml "$DIR")</string>
  </dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ProcessType</key><string>Background</string>
</dict>
</plist>
EOF
plutil -lint "$PLIST" >/dev/null

launchctl bootstrap "$DOMAIN" "$PLIST"
print "installed: $LABEL (hours=$HOURS, device=\"$DEVICE\", level=$LEVEL dBFS, ignore=\"$IGNORE\")"
print "log: ~/Library/Logs/d3v-keepalive.log"
