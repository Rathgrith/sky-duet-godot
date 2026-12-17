#!/bin/bash
# Keep the toolchain and editor settings private to this checkout.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
[[ $(uname -s) == Darwin ]] || { echo 'This bootstrap targets macOS build hosts.' >&2; exit 1; }
mkdir -p review/godot
cd review/godot
releases=https://github.com/godotengine/godot-builds/releases/download/4.5.1-stable
source_url=https://raw.githubusercontent.com/godotengine/godot/4.5.1-stable
template_dir=editor_data/export_templates/4.5.1.stable

# SHA-512 from the 4.5.1-stable release and the corresponding source tag.
fetch() {
  local file=$1 url=$2 expected=$3
  if [[ ! -f "$file" ]] || ! echo "$expected  $file" | shasum -a 512 -c - >/dev/null 2>&1; then
    echo "Downloading $file"
    curl -fLSs --retry 3 -o "$file.partial" "$url"
    echo "$expected  $file.partial" | shasum -a 512 -c -
    mv "$file.partial" "$file"
  fi
}

if [[ ! -x Godot.app/Contents/MacOS/Godot ]]; then
  fetch editor.zip "$releases/Godot_v4.5.1-stable_macos.universal.zip" a91a7c3bb2faefafef41624fbd75705b91aec509823d41db595a38b79819e0f2e9c85eecdc7429c3159d8070604a3f4b4425aaa6094d7bcac147f52c89181ce9
  ditto -x -k editor.zip .
fi
touch _sc_
[[ "$(Godot.app/Contents/MacOS/Godot --headless --version)" == 4.5.1.stable.official.f62fdbde1 ]]
for template in macos.zip windows_release_x86_64.exe linux_release.x86_64 linux_release.arm64; do
  if [[ ! -s "$template_dir/$template" ]]; then
    fetch templates.tpz "$releases/Godot_v4.5.1-stable_export_templates.tpz" 8a65c73541184fbcf1a7afedb37c9c15ed0f3babdaafe36ff47ccc515548ac84bc7563ba5b94c253e6085b121ac608b7e03d35dfc0b2c8c690a646a8755b57e5
    mkdir -p "$template_dir"
    unzip -joq templates.tpz templates/{macos.zip,windows_release_x86_64.exe,linux_release.x86_64,linux_release.arm64,version.txt} -d "$template_dir"
    break
  fi
done
fetch LICENSE.txt "$source_url/LICENSE.txt" a76a1bc7c6651bf9e3d6c738c2d5b1568142177c5177a29f7e6a55a0429afb4dc80bfbb3e2552803fcd3c05b2e7a1099d125030717e0ab5a31a19b6bf3cd21a7
fetch COPYRIGHT.txt "$source_url/COPYRIGHT.txt" 3cadf28ea7836cf9f0e51ef6db7820d43c44a1c79afd9932fa30845b44f9c392b021ff969e48fb3ba63ada169f9199b855c6a032149d31b5217a9204094645f9
