#!/bin/zsh
# Removes d3v-keepalive (LaunchAgent, script, tone). The log file is kept.
LABEL=de.dharmafrequencies.d3v-keepalive
for l in $LABEL local.d3v-keepalive; do
  launchctl bootout "gui/$(id -u)/$l" 2>/dev/null
  rm -f "$HOME/Library/LaunchAgents/$l.plist"
done
rm -rf "$HOME/Library/Application Support/d3v-keepalive"
print "removed. Log kept: ~/Library/Logs/d3v-keepalive.log"
