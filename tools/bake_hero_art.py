"""Original game sign + painted emitter swatches; uses the project's own CC0/procedural textures."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageEnhance
import struct,json,io
A=Path(__file__).resolve().parents[1]/"assets"
# Extract the original fictional emitter paint texture from its embedded GLB source.
raw=(A/"emitter_carbine.glb").read_bytes()
jlen=struct.unpack_from("<I",raw,12)[0];g=json.loads(raw[20:20+jlen])
binary=raw[28+jlen:]
im_meta=next(i for i in g["images"] if "copper-orange" in i.get("name","").lower())
view=g["bufferViews"][im_meta["bufferView"]];start=view.get("byteOffset",0)
im=Image.open(io.BytesIO(binary[start:start+view["byteLength"]])).convert("RGB")
col=np.asarray(im,dtype=np.float32)/255
# Preserve paint grain, abrasion/metal exposure and local value variations.
luma=col@np.array([.2126,.7152,.0722]); ratio=np.clip(luma/np.median(luma),.28,1.9)
sat=np.max(col,2)-np.min(col,2); wear=np.clip((.3-sat)/.3,0,1)*.52
for i,base in enumerate([[.24,.58,.68],[.61,.48,.31],[.22,.25,.30]],1):
    img=np.clip(np.array(base)*ratio[:,:,None],0,1)
    img=img*(1-wear[:,:,None])+col*wear[:,:,None]
    Image.fromarray((img*255).astype(np.uint8)).save(A/f"emitter_skin_{i}.jpg",quality=96,subsampling=0)
# Original weathered trade hall signage (not copied artwork).
w,h=1024,320
wood=Image.open(A/"frontier_wood.jpg").convert("RGB").resize((w,h))
rgb=np.asarray(wood,dtype=np.float32)/255
rgb=np.clip(rgb*np.array([.76,.47,.35]),0,1)
canvas=Image.fromarray((rgb*255).astype(np.uint8)).convert("RGB")
d=ImageDraw.Draw(canvas)
gold=(219,185,126);dark=(67,37,29)
d.rounded_rectangle((14,15,w-15,h-16),radius=33,outline=dark,width=16)
d.rounded_rectangle((30,29,w-31,h-30),radius=25,outline=gold,width=5)
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",78)
small=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",34)
for title,ft,y in [("COPPER SALOON",font,94),("CROSSING  •  EST. 1887",small,233)]:
    bounds=d.textbbox((0,0),title,font=ft); x=(w-(bounds[2]-bounds[0]))//2
    d.text((x+3,y+4),title,font=ft,fill=dark,stroke_width=1)
    d.text((x,y),title,font=ft,fill=gold,stroke_width=1)
for x in [80,w-80]:
    d.ellipse((x-19,50,x+19,88),outline=gold,width=4)
    d.line((x-22,68,x+22,68),fill=gold,width=3)
    d.line((x,46,x,92),fill=gold,width=3)
rng=np.random.default_rng(42)
pixels=np.asarray(canvas,dtype=np.float32)
grain=rng.normal(0,3,(h,w,1)); pixels=np.clip(pixels+grain,0,255)
Image.fromarray(pixels.astype(np.uint8)).save(A/"hero_saloon_sign.jpg",quality=93,subsampling=0)
