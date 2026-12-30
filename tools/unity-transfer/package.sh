#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT="${1:-$ROOT/build/unity-transfer}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
GODOT="${GODOT:-godot}"
GODOT_ROOT="$ROOT"
GODOT_OUT="$OUT"
case "$(uname -s)" in
 CYGWIN*|MSYS*|MINGW*)
  GODOT_ROOT="$(cygpath -am "$ROOT")"
  GODOT_OUT="$(cygpath -am "$OUT")";;
esac
"$GODOT" --headless --path "$GODOT_ROOT" --editor --import --quit
ARENA_TRANSFER_OUT="$GODOT_OUT" "$GODOT" --headless --path "$GODOT_ROOT" res://tools/export_unity_transfer.tscn
mkdir -p "$OUT/Characters" "$OUT/FictionalProps" "$OUT/Environment" "$OUT/Licenses" "$OUT/SFX"
for f in ranger_m.glb ranger_f.glb ranger_m_a.jpg ranger_m_b.jpg ranger_f_a.jpg ranger_f_b.jpg; do
 cp "$ROOT/assets/$f" "$OUT/Characters/"
done
for f in emitter_carbine_v3_ao.glb emitter_carbine_v3_lod.glb emitter_close_v2_ao.glb emitter_precision_v2_ao.glb emitter_support_v2_ao.glb view_arms_v3_ao.glb; do
 cp "$ROOT/assets/$f" "$OUT/FictionalProps/"
done
for f in frontier_sky_baked.jpg frontier_ground_color.jpg frontier_ground_light.png copper_banner.jpg premium_saloon_walkable_ao.glb premium_wagon_ao.glb premium_trade_atlas.glb premium_hotel_atlas.glb; do
 cp "$ROOT/assets/$f" "$OUT/Environment/"
done
cp "$ROOT"/assets/*LICENSE.txt "$OUT/Licenses/"
find "$ROOT/assets/sfx" -maxdepth 1 -type f -name '*.wav' -exec cp {} "$OUT/SFX/" \;
PYTHON="${ARENA_PYTHON:-python3}"
if ! "$PYTHON" -c 'import sys; assert sys.version_info >= (3,9)' >/dev/null 2>&1; then PYTHON=python; fi
"$PYTHON" - "$GODOT_OUT" <<'PY'
import json,struct,pathlib,sys
out=pathlib.Path(sys.argv[1])
p=out/'CopperCrossingWorld.glb'
with p.open('rb') as f:
 magic,version,size=struct.unpack('<4sII',f.read(12)); n,t=struct.unpack('<I4s',f.read(8))
 gltf=json.loads(f.read(n))
assert magic==b'glTF' and version==2 and size==p.stat().st_size
assert t==b'JSON' and len(gltf['meshes'])>=740 and len(gltf['images'])>=70
meta=json.loads((out/'CopperCrossingMetadata.json').read_text())
assert len(meta['collision_boxes'])==124 and len(meta['navigation_nodes'])==245 and len(meta['navigation_edges'])==878 and len(meta['cover_anchors'])==133
print('PORTABLE_TRANSFER_VERIFIED',len(gltf['meshes']),len(gltf['materials']),len(gltf['images']))
PY
