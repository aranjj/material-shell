#!/usr/bin/env bash
# Keep existing Print-key bindings compatible with the shell toolkit.
exec python3 "$(dirname "$0")/screenshot.py" "$@"
