import json,struct,io,sys
from PIL import Image
from pathlib import Path
for name in sys.argv[1:]:
 p=Path(name);raw=p.read_bytes()
 jlen=struct.unpack_from('<I',raw,12)[0];g=json.loads(raw[20:20+jlen]);b=raw[28+jlen:]
 images={im['bufferView']:im for im in g.get('images',[]) if 'bufferView' in im}
 chunks=bytearray()
 for i,v in enumerate(g['bufferViews']):
  offset=v.get('byteOffset',0);data=b[offset:offset+v['byteLength']]
  if i in images:
   im=images[i]
   if im['mimeType']=='image/png':
    img=Image.open(io.BytesIO(data))
    if img.mode!='RGBA' or img.getchannel('A').getextrema()==(255,255):
     rgb=img.convert('RGB');f=io.BytesIO();rgb.save(f,format='JPEG',quality=93,subsampling=0)
     if len(f.getvalue())<len(data):data=f.getvalue();im['mimeType']='image/jpeg'
  while len(chunks)%4:chunks.append(0)
  v['byteOffset']=len(chunks);v['byteLength']=len(data);chunks.extend(data)
 while len(chunks)%4:chunks.append(0)
 g['buffers'][0]['byteLength']=len(chunks)
 j=json.dumps(g,separators=(',',':')).encode();j+=b' '*((-len(j))%4)
 new=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(chunks))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(chunks),b'BIN\0')+chunks
 p.write_bytes(new);print(name,len(raw),'->',len(new))
 print('animations',[(a['name'],max(g['accessors'][s['input']]['max'][0] for s in a['samplers'])) for a in g['animations']])
 print('triangles',sum(g['accessors'][m['indices']]['count']//3 for x in g['meshes'] for m in x['primitives'] if 'indices' in m),'materials',len(g['materials']),'skins',len(g['skins']))
