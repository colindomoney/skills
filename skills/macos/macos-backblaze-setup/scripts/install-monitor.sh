#!/bin/sh
# Install the Backblaze monitor for the current user: script, config, LaunchAgent.
# usage: install-monitor.sh KUMA_PUSH_URL
# Re-running replaces the script and plist; an existing config is kept.
set -eu
url=${1:?usage: install-monitor.sh KUMA_PUSH_URL}
here=$(cd "$(dirname "$0")" && pwd)
app="$HOME/Library/Application Support/BackblazeMonitor"
cfg="$HOME/.config/backblaze-monitor/config"
plist="$HOME/Library/LaunchAgents/local.backblaze-monitor.plist"

mkdir -p "$app" "$(dirname "$cfg")" "$HOME/Library/LaunchAgents"
cp "$here/backblaze-endpoint-monitor.sh" "$app/"
chmod 755 "$app/backblaze-endpoint-monitor.sh"

if [ ! -e "$cfg" ]; then
    umask 077
    printf '%s\n' "# Uptime Kuma push URL for this machine (token is a secret)." \
        "KUMA_PUSH_URL=$url" \
        "# Hours without a completed backup or uploaded file before reporting down." \
        "MAX_HOURS=48" > "$cfg"
    chmod 600 "$cfg"
else
    echo "kept existing $cfg"
fi

cat > "$plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>local.backblaze-monitor</string>
    <key>ProgramArguments</key>
    <array><string>/bin/sh</string><string>$app/backblaze-endpoint-monitor.sh</string></array>
    <key>StartInterval</key><integer>3600</integer>
    <key>RunAtLoad</key><true/>
    <key>ProcessType</key><string>Background</string>
    <key>StandardOutPath</key><string>$HOME/Library/Logs/backblaze-monitor.log</string>
    <key>StandardErrorPath</key><string>$HOME/Library/Logs/backblaze-monitor.log</string>
</dict>
</plist>
PL
plutil -lint "$plist" >/dev/null

launchctl bootout "gui/$(id -u)/local.backblaze-monitor" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$plist"
echo "installed; first run happens now (RunAtLoad), then hourly"
