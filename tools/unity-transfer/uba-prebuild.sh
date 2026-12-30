#!/usr/bin/env bash
# Prepare the exact original world before Unity opens the project.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DEST="$ROOT/unity/Assets/Transfer"
mkdir -p "$DEST"
download_dir="$(mktemp -d)"
trap 'if [[ -n "${download_dir:-}" ]]; then rm -rf "$download_dir"; fi' EXIT
os="$(uname -s)"
case "$os" in
 CYGWIN*|MSYS*|MINGW*)
  # Unity's Cygwin environment may not have native Python installed.
  # Use an official pinned, checksum-verified portable interpreter if needed.
  if python -c 'import os,sys; assert os.name=="nt" and sys.version_info >= (3,9)' >/dev/null 2>&1; then
   export ARENA_PYTHON=python
  elif python3 -c 'import os,sys; assert os.name=="nt" and sys.version_info >= (3,9)' >/dev/null 2>&1; then
   export ARENA_PYTHON=python3
  else
   curl -fLSs --retry 2 -o "$download_dir/python.zip" 'https://www.python.org/ftp/python/3.13.13/python-3.13.13-embed-amd64.zip'
   echo "8766a8775746235e23cf5aee5027ab1060bb981d93110577adcf3508aa0cbd55  $download_dir/python.zip" | sha256sum -c -
   mkdir -p "$download_dir/python"
   # Windows has PowerShell even when the POSIX unzip utility is absent.
   export ARENA_PY_ZIP="$(cygpath -am "$download_dir/python.zip")"
   export ARENA_PY_DIR="$(cygpath -am "$download_dir/python")"
   powershell.exe -NoProfile -NonInteractive -Command '$ErrorActionPreference="Stop"; Expand-Archive -LiteralPath $env:ARENA_PY_ZIP -DestinationPath $env:ARENA_PY_DIR -Force'
   export ARENA_PYTHON="$download_dir/python/python.exe"
  fi
  ;;
 Linux*)
  if python3 -c 'import sys; assert sys.version_info >= (3,9)' >/dev/null 2>&1; then export ARENA_PYTHON=python3
  else export ARENA_PYTHON=python; fi
  ;;
 *) echo "Unsupported builder OS"; exit 1;;
esac
"$ARENA_PYTHON" --version
if command -v godot >/dev/null 2>&1 && godot --version | grep '^4\.8\.stable'; then
 export GODOT="$(command -v godot)"
else
 case "$os" in
  CYGWIN*|MSYS*|MINGW*)
   curl -fLSs --retry 2 -o "$download_dir/godot.zip" 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip'
   echo "a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001  $download_dir/godot.zip" | sha256sum -c -
   "$ARENA_PYTHON" -m zipfile -e "$(cygpath -am "$download_dir/godot.zip")" "$(cygpath -am "$download_dir")"
   export GODOT="$download_dir/Godot_v4.8-stable_win64_console.exe"
   ;;
  Linux*)
   curl -fLSs --retry 2 -o "$download_dir/godot.zip" 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip'
   echo "df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893  $download_dir/godot.zip" | sha256sum -c -
   "$ARENA_PYTHON" -m zipfile -e "$download_dir/godot.zip" "$download_dir"
   export GODOT="$download_dir/Godot_v4.8-stable_linux.x86_64"
   chmod +x "$GODOT"
   ;;
 esac
fi
bash "$ROOT/tools/unity-transfer/package.sh" "$DEST"
DEST_NATIVE="$DEST"
SCRIPT_NATIVE="$ROOT/tools/unity-transfer/externalize_textures.py"
VERIFY_SCRIPT="$ROOT/tools/unity-transfer/verify_unity_inputs.py"
POLISH_SCRIPT="$ROOT/tools/unity-transfer/polish_visual_inputs.py"
VERIFY_ROOT="$ROOT"
case "$os" in
 CYGWIN*|MSYS*|MINGW*)
  DEST_NATIVE="$(cygpath -am "$DEST")"
  SCRIPT_NATIVE="$(cygpath -am "$SCRIPT_NATIVE")"
  VERIFY_SCRIPT="$(cygpath -am "$VERIFY_SCRIPT")"
  POLISH_SCRIPT="$(cygpath -am "$POLISH_SCRIPT")"
  VERIFY_ROOT="$(cygpath -am "$ROOT")";;
esac
# Preserve Godot fallback sources. The transfer receives anatomically continuous
# arms and a close-detail model for each of the two human rigs.
"$ARENA_PYTHON" "$VERIFY_ROOT/tools/unity-transfer/prepare_character_art.py" \
  "$VERIFY_ROOT/assets/view_arms.glb" "$DEST_NATIVE/FictionalProps/view_arms_v3_ao.glb"
for sex in m f; do
  cp "$DEST_NATIVE/Characters/ranger_${sex}.glb" "$DEST_NATIVE/Characters/ranger_${sex}_lod.glb"
  cp "$VERIFY_ROOT/assets/unity-art/characters/ranger_${sex}_detail.glb" "$DEST_NATIVE/Characters/ranger_${sex}.glb"
  cp "$VERIFY_ROOT/assets/unity-art/characters/ranger_${sex}_detail_b.jpg" "$DEST_NATIVE/Characters/ranger_${sex}_b.jpg"
done
"$ARENA_PYTHON" "$SCRIPT_NATIVE" "$DEST_NATIVE"
"$ARENA_PYTHON" "$POLISH_SCRIPT" "$VERIFY_ROOT"
cp "$ROOT/assets/unity-art/field_finish_color.jpg" "$DEST/FictionalProps/field_finish_color.jpg"
"$ARENA_PYTHON" "$VERIFY_SCRIPT" "$VERIFY_ROOT"
echo "UNITY_INPUT_READY $DEST"
