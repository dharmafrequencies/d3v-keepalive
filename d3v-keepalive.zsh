#!/bin/zsh
# d3v-keepalive: keeps ADAM Audio D3V monitors awake for IDLE_HOURS after the
# last playback by playing an inaudible tone (30 Hz, -50 dBFS by default). Afterwards the
# monitors' own auto-standby (5 min, firmware 1.7) takes over as usual.
#
# "Audio is playing" is detected via coreaudiod power assertions
# (pmset -g assertions) with "audio-out" on DEVICE. The keep-alive tone itself
# (afplay + tone.wav) does not count. Starting the service (login) counts as
# playback.
#
# Settings (environment, set by install.sh in the LaunchAgent plist):
#   IDLE_HOURS  hours to stay awake after the last playback   (default 2)
#   DEVICE      CoreAudio output device name (substring)      (default "ADAM Audio D3V")
#   D3V_DIR     folder with tone.wav                          (default ~/Library/Application Support/d3v-keepalive)

IDLE_HOURS=${IDLE_HOURS:-2}
DEVICE=${DEVICE:-"ADAM Audio D3V"}
DIR=${D3V_DIR:-"$HOME/Library/Application Support/d3v-keepalive"}
TONE="$DIR/tone.wav"
LOG="$HOME/Library/Logs/d3v-keepalive.log"
INTERVAL=30                       # seconds between checks
export LC_ALL=C

idle_secs=$(( IDLE_HOURS * 3600 ))
last_active=$(date +%s)           # service start (login) counts as playback
player=""

log() { print -r -- "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"; }

# PIDs currently playing to DEVICE (according to coreaudiod)
device_pids() {
  pmset -g assertions 2>/dev/null | awk -v dev="$DEVICE" '
    /^ *pid [0-9]+\(/ { ca = ($0 ~ /\(coreaudiod\)/); n = 0; next }
    ca && /Created for PID:/ {
      n = 0; for (i = 4; i <= NF; i++) { p = $i; gsub(/[^0-9]/, "", p); if (p != "") pids[++n] = p }
      next }
    ca && /Resources:/ && /audio-out/ && index($0, dev) {
      for (i = 1; i <= n; i++) print pids[i]; n = 0 }'
}

other_audio() {
  local p args
  for p in $(device_pids); do
    args=$(ps -o args= -p "$p" 2>/dev/null)
    [[ "$args" == *afplay*"$TONE"* ]] && continue
    return 0
  done
  return 1
}

device_is_default() {
  system_profiler SPAudioDataType 2>/dev/null | awk -v dev="$DEVICE" '
    /^        [^ ].*:$/ { cur = $0 }
    /Default Output Device: Yes/ && index(cur, dev) { found = 1 }
    END { exit !found }'
}

player_running() { [[ -n "$player" ]] && kill -0 "$player" 2>/dev/null }

start_player() {
  player_running && return
  device_is_default || return     # output is not the D3V -> do nothing
  ( while :; do afplay "$TONE" || sleep 5; done ) &
  player=$!
  log "keep-alive started (pid $player)"
}

stop_player() {
  player_running || { player=""; return }
  pkill -P "$player" 2>/dev/null; kill "$player" 2>/dev/null
  wait "$player" 2>/dev/null
  log "keep-alive stopped"
  player=""
}

trap 'stop_player; exit 0' TERM INT HUP

if [[ ! -r "$TONE" ]]; then
  log "error: $TONE not found, run install.sh"
  exit 1
fi

log "service started (IDLE_HOURS=$IDLE_HOURS, DEVICE=$DEVICE)"
was_active=0
while :; do
  now=$(date +%s)
  if other_audio; then
    last_active=$now
    (( was_active )) || log "audio on $DEVICE detected"
    was_active=1
    stop_player                   # music keeps the monitors awake by itself
  else
    (( was_active )) && log "audio ended, keeping awake for $IDLE_HOURS h"
    was_active=0
    if (( now - last_active < idle_secs )); then
      start_player
    else
      player_running && log "$IDLE_HOURS h without audio -> monitors may go to standby"
      stop_player
    fi
  fi
  sleep $INTERVAL & wait $!      # interruptible: TERM is handled at once
done
