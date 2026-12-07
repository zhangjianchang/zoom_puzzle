# GodotSteam (not vendored)

This folder is a placeholder. The GodotSteam binaries are intentionally NOT committed.

- Official source: the GodotSteam GDExtension for Godot 4.4+, from the official
  GodotSteam project's GitHub releases.
- Before making a Steam build, a human downloads that release and drops the addon
  contents into this folder, then records the version in `VERSION.txt`.
- The web export excludes this folder (no Steam on web).
- Until then, `PlatformService` uses the Null backend (see `core/platform/`).

## App id

`application/steam/app_id` in `project.godot` is set to 480, Valve's public
Spacewar test app id, as a placeholder. A human must replace it with the real
app id. A local, git-ignored `steam_appid.txt` at the repo root (also 480) is
used when launching outside Steam.
