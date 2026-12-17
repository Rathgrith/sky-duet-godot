#!/bin/bash
# Run from a macOS machine with Apple's command-line tools.
set -euo pipefail
export COPYFILE_DISABLE=1 LC_ALL=C
cd "$(dirname "$0")/.."
root=$PWD
cache=$root/review/godot
project=${GODOT_PROJECT:-$root/godot}
output=${GODOT_OUTPUT:-$root/build/native}
[[ -f "$project/project.godot" ]] || { echo "Missing project at $project" >&2; exit 1; }
bash tools/setup-godot.sh
mkdir -p "$output"
output=$(cd "$output" && pwd)
stage=$(mktemp -d "$output/.package.XXXXXX")
trap 'rm -rf "$stage"' EXIT
engine="$cache/Godot.app/Contents/MacOS/Godot"

run_godot() {
  local label=$1 log
  shift
  log="$cache/export-$label.log"
  echo "Godot 4.5.1  /  $label"
  if ! "$engine" --headless --path "$project" "$@" >"$log" 2>&1 ||
      grep -qE '^(SCRIPT ERROR:|ERROR:)' "$log"; then
    grep -A3 -E '^(SCRIPT ERROR:|ERROR:)' "$log" >&2 || tail -20 "$log" >&2
    echo "Failed. Log at $log" >&2
    return 1
  fi
}

notices() {
  local folder="$1/Notices"
  mkdir -p "$folder"
  cp "$cache/LICENSE.txt" "$folder/Godot-LICENSE.txt"
  cp "$cache/COPYRIGHT.txt" "$folder/Godot-COPYRIGHT.txt"
  cp "$root/CREDITS.txt" "$folder/SkyDuet-CREDITS.txt"
  cp "$project/assets/ui/MA-LICENSE.txt" "$folder/Ma-Shan-Zheng.txt"
  cp "$root/README.md" "$root/README.zh-CN.md" "$folder/"
  [[ ! -f "$project/assets/ui/OFL.txt" ]] || cp "$project/assets/ui/OFL.txt" "$folder/"
}

for name in flanker hornet tomcat rafale raptor felon; do
  [[ -s "$project/assets/units/$name.glb" ]] || { echo "Missing $name.glb" >&2; exit 1; }
done
for name in wing_red wing_gold; do
  [[ -s "$project/assets/units/$name.glb" ]] || { echo "Missing $name.glb" >&2; exit 1; }
done
run_godot import --import
app=$stage/SkyDuet.app
run_godot macOS --export-release macOS "$app"
notices "$app/Contents/Resources"
exe=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")
lipo "$app/Contents/MacOS/$exe" -verify_arch arm64 x86_64
icon=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$app/Contents/Info.plist")
cmp desktop/icons/icon.icns "$app/Contents/Resources/$icon"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict "$app"
(cd "$stage" && zip -X -1qr -y SkyDuet-macOS-universal.zip SkyDuet.app)

for target in Windows-x64 Linux-x64 Linux-arm64; do
  dir=SkyDuet-$target
  mkdir -p "$stage/$dir"
  exe=SkyDuet
  if [[ "$target" == Windows-* ]]; then exe=SkyDuet.exe; fi
  run_godot "$target" --export-release "${target/-/ }" "$stage/$dir/$exe"
  [[ -s "$stage/$dir/$exe" && -s "$stage/$dir/SkyDuet.pck" ]]
  notices "$stage/$dir"
  if [[ "$target" == Windows-* ]]; then
    file "$stage/$dir/$exe" | grep -q 'PE32+.*x86-64'
    # Godot preserves six sizes from the source ICO as individual PE resources.
    # Check the actual embedded images in the exported application.
    python3 - "$stage/$dir/$exe" desktop/icons/icon.ico <<'PY'
import mmap
from pathlib import Path
import struct
import sys

icon = Path(sys.argv[2]).read_bytes()
count = struct.unpack_from("<H", icon, 4)[0]
pending = {16, 32, 48, 64, 128, 256}
with open(sys.argv[1], "rb") as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as exe:
    for i in range(count):
        width, height, _, _, _, _, size, offset = struct.unpack_from("<4B2H2I", icon, 6 + 16*i)
        if width == height and size and exe.find(icon[offset:offset + size]) >= 0:
            pending.discard(width or 256)
if pending:
    raise SystemExit("Missing Windows application icon sizes: " + str(sorted(pending)))
PY
    (cd "$stage" && zip -X -1qr "$dir.zip" "$dir")
  else
    chmod +x "$stage/$dir/$exe"
    cp desktop/icons/icon.png "$stage/$dir/SkyDuet.png"
    if [[ "$target" == Linux-arm64 ]]; then arch=aarch64; else arch=x86-64; fi
    file "$stage/$dir/$exe" | grep -q "ELF 64-bit.*$arch"
    # Preserve executable modes without the build machine's ownership or xattrs.
    python3 - "$stage/$dir" <<'PY'
import tarfile
from pathlib import Path
import sys

def public_entry(info):
    info.uid = info.gid = 0
    info.uname = info.gname = ""
    info.pax_headers = {}
    return info

folder = Path(sys.argv[1])
with tarfile.open(str(folder) + ".tar.gz", "w:gz", format=tarfile.USTAR_FORMAT, compresslevel=1) as archive:
    archive.add(folder, arcname=folder.name, filter=public_entry)
PY
  fi
  # The archive is complete. Release the uncompressed temporary export
  # before allocating another copy of the same game on a small disk.
  rm -r -- "$stage/$dir"
done

(cd "$stage" && shasum -a 256 ./*.zip ./*.tar.gz > SHA256SUMS.txt)
if [[ -e "$output/SkyDuet.app" ]]; then
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$output/SkyDuet.app/Contents/Info.plist")" == io.github.rathgrith.skyduet ]]
  mv "$output/SkyDuet.app" "$stage/previous.app"
fi
mv "$app" "$stage/"*.zip "$stage/"*.tar.gz "$stage/SHA256SUMS.txt" "$output/"
echo "Built and verified binaries in $output"
