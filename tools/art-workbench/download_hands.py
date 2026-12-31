"""Fetch only the pinned CC0 character hand art; verify all bytes before use."""
import hashlib,json,pathlib,urllib.request
root=pathlib.Path(__file__).parent/'hands'
base='https://raw.githubusercontent.com/GodotVR/godot-xr-tools/6c6189bdfcdf855052ef1aeb9f3e0ec4c7a7eb60/addons/godot-xr-tools/hands/'
for name,entry in json.loads((root/'source_manifest.json').read_text()).items():
 p=root/name
 data=p.read_bytes() if p.exists() else urllib.request.urlopen(base+entry['relative_path'],timeout=30).read()
 if hashlib.sha256(data).hexdigest()!=entry['sha256']:raise ValueError(f'Unexpected asset hash: {name}')
 if not p.exists():p.write_bytes(data)
 print('VERIFIED',name,len(data))
