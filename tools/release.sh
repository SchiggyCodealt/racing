#!/usr/bin/env bash
# release.sh: build the Windows zip of a version from a clean copy of the project.
# ------------------------------------------------------------------
#   tools/release.sh 6.27.0            -> build/TrackRush-6.27.0-windows.zip
#   GODOT=/path/to/godot tools/release.sh 6.27.0
# Copies the files git knows (tracked, and new ones not ignored) as they are in the working tree to
# a temporary folder, imports them from scratch (no stale .godot cache; or see IMPORTED below), exports the "Windows
# Desktop" preset and zips TrackRush.exe, the training library next to it and docs/windows-readme.txt
# (as README.txt) and the credits. Needs the 4.7.2 export templates. The version in project.godot and
# export_presets.cfg is not changed here: bump it first.
set -euo pipefail
ver="${1:?usage: tools/release.sh <version>}"
godot="${GODOT:-godot}"
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
grep -q "config/version=\"$ver\"" "$root/project.godot" || { echo "project.godot is not at version $ver" >&2; exit 1; }
(cd "$root" && git ls-files -co --exclude-standard -z | tar --null -T - -cf - 2>/dev/null) | tar -xf - -C "$work"
mkdir -p "$work/build/windows"
# (IMPORTED=<project folder> tools/release.sh ...: begin with what is imported there already; Godot checks every file against it)
if [ -n "${IMPORTED:-}" ]; then cp -a "$IMPORTED/.godot" "$work/.godot"; fi
"$godot" --headless --path "$work" --import >"$work/import.log" 2>&1 || true
"$godot" --headless --path "$work" --import >>"$work/import.log" 2>&1 || true
timeout 900 "$godot" --headless --path "$work" --script res://tools/pack_ground.gd -- --here >"$work/ground.log" 2>&1 || { cat "$work/ground.log" >&2; exit 1; }
grep "^ground" "$work/ground.log"
"$godot" --headless --path "$work" --export-release "Windows Desktop" "$work/build/windows/TrackRush.exe" >"$work/export.log" 2>&1 || { tail -20 "$work/export.log" >&2; exit 1; }
if grep -E "^(ERROR|SCRIPT ERROR)" "$work/export.log" | grep -v "export_presets\|RID\|leaked" >&2; then
	echo "the export printed errors (above)" >&2
	exit 1
fi
dll="libtrackrush.windows.template_release.x86_64.dll"
test -s "$work/build/windows/TrackRush.exe" && test -s "$work/build/windows/$dll" || { echo "the export did not write TrackRush.exe and $dll" >&2; tail -20 "$work/export.log" >&2; exit 1; }
cp "$root/docs/windows-readme.txt" "$work/build/windows/README.txt"
grep -q "Track Rush $ver " "$work/build/windows/README.txt" || { echo "docs/windows-readme.txt is not for version $ver" >&2; exit 1; }
# whose work is in the game: the lists beside the assets, one after the other
{ for f in "$root"/assets/real/CREDITS.*.md "$root"/assets/audio/CREDITS.md "$root"/data/CREDITS.md; do cat "$f"; printf '\n\n'; done; } | sed 's/$/\r/' > "$work/build/windows/CREDITS.txt"
mkdir -p "$root/build"
out="$root/build/TrackRush-$ver-windows.zip"
rm -f "$out"
# (7-Zip packs the same kind of zip a little smaller, where it is installed)
if command -v 7z >/dev/null; then
	(cd "$work/build/windows" && 7z a -bd -tzip -mx=9 -mfb=64 -mpass=1 "$out" README.txt CREDITS.txt "$dll" TrackRush.exe >/dev/null)
else
	(cd "$work/build/windows" && zip -q -X "$out" README.txt CREDITS.txt "$dll" TrackRush.exe)
fi
ls -la "$out"
