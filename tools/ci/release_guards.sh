#!/usr/bin/env bash
# Fail-fast guards for a Steam release build. Usage: release_guards.sh <repo_root>
set -euo pipefail
root="${1:?usage: release_guards.sh <repo_root>}"

# (a) The GodotSteam GDExtension must be vendored, else the build silently
# runs the Null platform backend.
if ! find "$root/addons/godotsteam" -name '*.gdextension' -print -quit 2>/dev/null | grep -q .; then
    echo "ERROR: no *.gdextension in addons/godotsteam/. Vendor GodotSteam per addons/godotsteam/README.md." >&2
    exit 1
fi

# (b) The placeholder Spacewar app id (480) must not ship: restartAppIfNecessary
# would relaunch into Spacewar.
app_id="$(sed -n 's/^steam\/app_id=\([0-9]*\).*/\1/p' "$root/project.godot" | head -n 1)"
if [[ -z "$app_id" || "$app_id" == "480" ]]; then
    echo "ERROR: application/steam/app_id in project.godot is '${app_id:-missing}' (480 = Spacewar placeholder). Set the real App ID." >&2
    exit 1
fi
echo "release guards OK (app_id=$app_id)"
