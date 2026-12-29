#!/bin/bash
# Shows a new code for the app. The app opens this in Terminal.
exec "$(dirname "$0")/install_agent_helper.sh" --pair
