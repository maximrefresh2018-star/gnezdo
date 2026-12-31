import json,pathlib
root=pathlib.Path(__file__).parent; p=json.loads((root/'pose-extract/poses.json').read_text()); hands=root/'hands'
for side in ('L','R'):
 for pose in ('Cup','Hold','Rounded','Default pose'):
  j=json.loads((hands/f'Hand_Glove_{side}.gltf').read_text())
  for n in j['nodes']:
   if n.get('name') in p[side][pose]: n['rotation']=p[side][pose][n['name']]
  j['images']=[{'uri':name} for name in ['glove_caucasian_green_camo.png','glove_fingerless_normal.png','glove_fingerless_occlusionRoughnessMetallic.png']];j['textures']=[{'source':i} for i in range(3)]
  j['materials']=[{'name':'Copper Field Glove','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicRoughnessTexture':{'index':2},'metallicFactor':0,'roughnessFactor':.9},'normalTexture':{'index':1,'scale':.25},'occlusionTexture':{'index':2,'strength':.55}}]
  for m in j['meshes']:
   for prim in m['primitives']: prim['material']=0
  (hands/f'{side}-{pose.replace(" ","_")}.gltf').write_text(json.dumps(j))
