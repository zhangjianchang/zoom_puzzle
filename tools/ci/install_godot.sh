#!/usr/bin/env bash
# Installs Godot 4.7.2 (linux x86_64) and its export templates for CI.
# Last line of stdout is the path to the Godot binary.
set -euo pipefail

VERSION="4.7.2"
BASE_URL="https://github.com/godotengine/godot/releases/download/${VERSION}-stable"
BIN_ZIP="Godot_v${VERSION}-stable_linux.x86_64.zip"
TPZ="Godot_v${VERSION}-stable_export_templates.tpz"
TEMPLATE_DIR="${HOME}/.local/share/godot/export_templates/${VERSION}.stable"
INSTALL_DIR="${HOME}/.local/share/godot/bin"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -fsSL -o "$tmp/$BIN_ZIP" "$BASE_URL/$BIN_ZIP"
curl -fsSL -o "$tmp/$TPZ" "$BASE_URL/$TPZ"

mkdir -p "$INSTALL_DIR" "$TEMPLATE_DIR" "$tmp/bin" "$tmp/tpz"
unzip -q "$tmp/$BIN_ZIP" -d "$tmp/bin"
mv "$tmp/bin/Godot_v${VERSION}-stable_linux.x86_64" "$INSTALL_DIR/godot"
chmod +x "$INSTALL_DIR/godot"

# The .tpz unzips to a templates/ folder; its contents go straight into TEMPLATE_DIR.
unzip -q "$tmp/$TPZ" -d "$tmp/tpz"
mv "$tmp/tpz/templates/"* "$TEMPLATE_DIR/"

echo "$INSTALL_DIR/godot"
