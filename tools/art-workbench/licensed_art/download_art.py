"""Fetch the pinned CC0 visual game-art inputs only and confirm hashes."""
import hashlib,json,sys,urllib.request
from pathlib import Path
root=Path(__file__).parent
manifest=json.loads((root/'source_manifest.json').read_text())
dest=Path(sys.argv[-1]);dest.mkdir(parents=True,exist_ok=True)
for record in manifest['files']:
 p=dest/record['name']
 if not p.exists():
  with urllib.request.urlopen(record['url'],timeout=120) as resp,p.open('wb') as f:
   while chunk:=resp.read(1024*1024):f.write(chunk)
 got=hashlib.sha256(p.read_bytes()).hexdigest()
 if got!=record['sha256']:raise RuntimeError('Source file checksum mismatch: '+p.name)
 print('VERIFIED_CC0_INPUT',p.name,got)
