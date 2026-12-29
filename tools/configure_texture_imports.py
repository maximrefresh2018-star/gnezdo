"""Configure mipmaps and GPU texture compression for the selected runtime art.
Run after the editor's initial GLB image extraction and before export. This is
needed for scripted/dynamically loaded materials, which the editor cannot
reliably classify as 3D resources without opening every scene.
"""
from pathlib import Path
import re,sys
root=Path(__file__).resolve().parents[1]
preset=(root/'export_presets.cfg').read_text()
line=next(x for x in preset.splitlines() if x.startswith('export_files='))
files=[x.removeprefix('res://') for x in re.findall(r'"(res://[^"]+)"',line)]
assets=root/'assets'
textures=set()
for f in files:
 p=root/f
 if p.suffix.lower() in ('.jpg','.jpeg','.png','.webp'):textures.add(p)
 elif p.suffix.lower()=='.glb':
  for n in p.parent.glob(p.stem+'_*'):
   if n.suffix.lower() in ('.jpg','.jpeg','.png','.webp'):textures.add(n)
count=0;compressed=0;changed=0;verify="--verify" in sys.argv
mobile_bytes=0
for image in sorted(textures):
 p=Path(str(image)+'.import')
 if not p.exists():continue
 s=p.read_text();original=s
 # Soft numerical data and small alpha contacts retain lossless storage;
 # other runtime images use portable S3TC/ETC2 GPU-compressed mip chains.
 is_data=image.name in ('frontier_ground_light.png','frontier_contact.png')
 mode=0 if is_data else 2
 is_normal=('_n.' in image.name.lower() or 'normal' in image.name.lower())
 params={'compress/mode':str(mode),'compress/high_quality':'false','compress/normal_map':'1' if is_normal else '0','mipmaps/generate':'true'}
 for k,v in params.items():s=re.sub(r'^'+re.escape(k)+r'=[^\n]*',k+'='+v,s,flags=re.M)
 count+=1
 if mode==2:compressed+=1
 if verify:
  assert 'mipmaps/generate=true' in original,image
  if mode==2:
   assert '"vram_texture": true' in original,image
   m=re.search(r'^path\.etc2="res://([^"]+)"',original,re.M)
   assert m and (root/m.group(1)).is_file(),image
   mobile_bytes+=(root/m.group(1)).stat().st_size
 elif s!=original:
  p.write_text(s);changed+=1
print(f'ARENA_TEXTURE_IMPORTS selected={count} vram={compressed} changed={changed}')
assert count>=35 and compressed>=30, 'runtime image extraction incomplete'

if verify:print(f"ARENA_TEXTURE_VERIFY mobile_etc2_bytes={mobile_bytes} mipmaps=enabled")
