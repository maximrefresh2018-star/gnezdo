#!/usr/bin/env bash
# Prepare the exact original world before Unity opens the project.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DEST="$ROOT/unity/Assets/Transfer"
mkdir -p "$DEST"
download_dir=""
if command -v godot >/dev/null 2>&1 && godot --version | grep '^4\.8\.stable'; then
 export GODOT="$(command -v godot)"
else
 download_dir="$(mktemp -d)"
 trap 'if [[ -n "${download_dir:-}" ]]; then rm -rf "$download_dir"; fi' EXIT
 case "$(uname -s)" in
  CYGWIN*|MSYS*|MINGW*) 
   curl -fLSs --retry 2 -o "$download_dir/godot.zip" 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip'
   echo "a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001  $download_dir/godot.zip" | sha256sum -c -
   unzip -q "$download_dir/godot.zip" -d "$download_dir"
   export GODOT="$download_dir/Godot_v4.8-stable_win64_console.exe"
   ;;
  Linux*)
   curl -fLSs --retry 2 -o "$download_dir/godot.zip" 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip'
   echo "df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893  $download_dir/godot.zip" | sha256sum -c -
   unzip -q "$download_dir/godot.zip" -d "$download_dir"
   export GODOT="$download_dir/Godot_v4.8-stable_linux.x86_64"
   chmod +x "$GODOT"
   ;;
  *) echo "Unsupported builder OS"; exit 1;;
 esac
fi
bash "$ROOT/tools/unity-transfer/package.sh" "$DEST"
PYTHON=python3
command -v "$PYTHON" >/dev/null 2>&1 || PYTHON=python
DEST_NATIVE="$DEST"
SCRIPT_NATIVE="$ROOT/tools/unity-transfer/externalize_textures.py"
case "$(uname -s)" in
 CYGWIN*|MSYS*|MINGW*) DEST_NATIVE="$(cygpath -am "$DEST")"; SCRIPT_NATIVE="$(cygpath -am "$ROOT/tools/unity-transfer/externalize_textures.py")";;
esac
"$PYTHON" "$SCRIPT_NATIVE" "$DEST_NATIVE"
VERIFY_SCRIPT="$ROOT/tools/unity-transfer/verify_unity_inputs.py"
VERIFY_ROOT="$ROOT"
case "$(uname -s)" in
 CYGWIN*|MSYS*|MINGW*) VERIFY_SCRIPT="$(cygpath -am "$VERIFY_SCRIPT")"; VERIFY_ROOT="$(cygpath -am "$ROOT")";;
esac
"$PYTHON" "$VERIFY_SCRIPT" "$VERIFY_ROOT"
echo "UNITY_INPUT_READY $DEST"
