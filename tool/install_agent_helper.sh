#!/bin/bash
# Installs the Smart Planner helper for the current Mac user and starts it at
# login. Run again to update it.
#
#   tool/install_agent_helper.sh              install or update
#   tool/install_agent_helper.sh --pair       show a new code for the app
#   tool/install_agent_helper.sh --uninstall  remove it and all its data
set -euo pipefail

label="com.litesystems.smartplanner.helper"
home="$HOME/Library/Application Support/SmartPlannerHelper"
program="$home/planner-agent-helper"
agent="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"

if [ "$(uname)" != "Darwin" ]; then
  echo "The helper runs on macOS only." >&2
  exit 1
fi

stop_helper() {
  launchctl bootout "$domain/$label" 2>/dev/null || true
  # bootout returns before the program has gone.
  for _ in $(seq 1 50); do
    launchctl print "$domain/$label" >/dev/null 2>&1 || return 0
    sleep 0.1
  done
}

case "${1:-}" in
  --uninstall)
    stop_helper
    rm -f "$agent"
    rm -rf "$home"
    echo "The helper and its data were removed."
    exit 0
    ;;
  --pair)
    if [ ! -x "$program" ]; then
      echo "Install the helper first: run this script without options." >&2
      exit 1
    fi
    exec "$program" pair
    ;;
  "") ;;
  *)
    sed -n '2,8p' "$0"
    exit 64
    ;;
esac

if ! command -v dart >/dev/null; then
  echo "Dart was not found. It comes with Flutter: https://docs.flutter.dev/get-started" >&2
  exit 1
fi

source_dir="$(cd "$(dirname "$0")/../agent_helper" && pwd)"
build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT

echo "Building the helper..."
# In a copy, because the source may be inside the signed app.
mkdir "$build/source"
cp -R "$source_dir/bin" "$source_dir/lib" "$source_dir/pubspec.yaml" \
  "$source_dir/pubspec.lock" "$build/source/"
(cd "$build/source" && dart pub get >/dev/null &&
  dart compile exe bin/planner_agent_helper.dart -o "$build/helper" >/dev/null)

stop_helper
mkdir -p "$home" "$HOME/Library/LaunchAgents"
chmod 700 "$home"
mv "$build/helper" "$program"
chmod 700 "$program"

plist() { /usr/libexec/PlistBuddy -c "$1" "$agent" >/dev/null; }
rm -f "$agent"
plist "Add :Label string $label"
plist "Add :ProgramArguments array"
plist "Add :ProgramArguments:0 string"
/usr/libexec/PlistBuddy -c "Set :ProgramArguments:0 $program" "$agent"
plist "Add :ProgramArguments:1 string serve"
plist "Add :RunAtLoad bool true"
plist "Add :KeepAlive dict"
plist "Add :KeepAlive:SuccessfulExit bool false"
plist "Add :ThrottleInterval integer 30"
plist "Add :ProcessType string Background"
plist "Add :StandardErrorPath string"
/usr/libexec/PlistBuddy -c "Set :StandardErrorPath $home/helper.log" "$agent"
plutil -lint "$agent" >/dev/null

launchctl bootstrap "$domain" "$agent"
echo "The helper is running and will start when you log in."
echo
# An update keeps the pairing.
[ -f "$home/token.json" ] || { "$program" pair; echo; }
echo "For a new code later, run this script with --pair."
