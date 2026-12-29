"""Normalize each baked animation clip to begin at t=0 (no one-frame stall)."""
import json,struct,sys
from pathlib import Path
for name in sys.argv[1:]:
 p=Path(name);raw=p.read_bytes()
 size=struct.unpack_from('<I',raw,12)[0];g=json.loads(raw[20:20+size]);buf=bytearray(raw[28+size:])
 processed=set()
 for a in g['animations']:
  inputs={s['input'] for s in a['samplers']}
  for i in inputs:
   if i in processed:continue
   processed.add(i)
   ac=g['accessors'][i];assert ac['componentType']==5126 and ac['type']=='SCALAR'
   v=g['bufferViews'][ac['bufferView']];off=v.get('byteOffset',0)+ac.get('byteOffset',0);stride=v.get('byteStride',4)
   minimum=struct.unpack_from('<f',buf,off)[0]
   values=[]
   for n in range(ac['count']):
    j=off+n*stride;t=struct.unpack_from('<f',buf,j)[0]-minimum;struct.pack_into('<f',buf,j,t);values.append(t)
   ac['min']=[min(values)];ac['max']=[max(values)]
  print(a['name'],'duration',max(g['accessors'][i]['max'][0] for i in inputs))
 j=json.dumps(g,separators=(',',':')).encode();j+=b' '*((-len(j))%4)
 p.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(buf))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
