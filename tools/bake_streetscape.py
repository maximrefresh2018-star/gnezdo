"""Original seamless masonry, textile normal maps and Copper Crossing signs."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
from scipy.ndimage import gaussian_filter
A=Path(__file__).resolve().parents[1]/'assets'
rng=np.random.default_rng(763)
N=1024
y,x=np.indices((N,N));row=y//128;u=(x+(row%2)*128)%256;v=y%128
# A subtly chipped, rounded mortar boundary with seamless tile noise.
noise=gaussian_filter(rng.normal(0,1,(N,N)),3,mode='wrap')
warp=3.0*noise/(noise.std()+1e-6)
edge=np.minimum(np.minimum(u+warp,255-u-warp),np.minimum(v+warp,127-v-warp))
bevel=np.clip((edge-4)/8,0,1);bevel=bevel*bevel*(3-2*bevel)
brick=np.array([151,83,56.],np.float32)
colors=rng.normal(0,13,(8,4,1))+rng.normal(0,4,(8,4,3))
col=brick+colors[row,((x+(row%2)*128)//256)%4]
coarse=gaussian_filter(rng.normal(0,1,(N,N)),9,mode='wrap')
coarse=coarse/coarse.std()
detail=gaussian_filter(rng.normal(0,1,(N,N)),.65,mode='wrap')
detail=detail/detail.std()
sand=gaussian_filter(rng.normal(0,1,(N,N)),1.6,mode='wrap')
sand=sand/sand.std()
color=col+coarse[:,:,None]*8+detail[:,:,None]*4
# Burnished orange ridges, soot pits, lime-weathered spots.
color += np.maximum(0,(sand-1.6))[:,:,None]*8
mortar=np.array([113,102,88.])+detail[:,:,None]*4+coarse[:,:,None]*5
color=color*bevel[:,:,None]+mortar*(1-bevel[:,:,None])
color-=np.exp(-((edge-7)/3)**2)[:,:,None]*9
color=np.clip(color,0,255).astype('uint8')
Image.fromarray(color).save(A/'copper_brick.jpg',quality=95,subsampling=0)
height=.037*bevel+.0025*coarse+.0009*detail
def normal(height,name,strength=1.0):
    dx=(np.roll(height,-1,axis=1)-np.roll(height,1,axis=1))*strength
    dy=(np.roll(height,-1,axis=0)-np.roll(height,1,axis=0))*strength
    n=np.stack((-dx,dy,np.ones_like(dx)),axis=-1)
    n=n/np.linalg.norm(n,axis=-1,keepdims=True)
    Image.fromarray(np.uint8(np.clip((n*.5+.5)*255,0,255))).save(A/name,quality=95,subsampling=0)
normal(height,'copper_brick_n.jpg',120)
for src,dest,power in [('premium_canvas.jpg','premium_canvas_n.jpg',13),('premium_trim.jpg','premium_trim_n.jpg',7)]:
    gray=np.asarray(Image.open(A/src).convert('L'),dtype=np.float32)/255
    gray=gaussian_filter(gray,.75,mode='wrap')
    normal(gray,dest,power)
# Woven vertical banner, with original crossed mining tools and typographic border.
W,H=512,768
y,x=np.indices((H,W))
fold=(.75+.15*np.sin(x/W*2*np.pi+.8)+.06*np.cos(x/W*6*np.pi))
v=np.array([139,58,34.])*(fold[:,:,None])+rng.normal(0,2.1,(H,W,1))
im=Image.fromarray(np.uint8(np.clip(v,0,255)));d=ImageDraw.Draw(im)
font='/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'
f=ImageFont.truetype(font,60)
gold=(224,177,106)
d.rounded_rectangle((24,26,488,739),radius=15,outline=(75,33,20),width=12)
d.rounded_rectangle((40,42,472,724),radius=8,outline=gold,width=5)
for at,word in [(163,'COPPER'),(235,'CROSSING')]:
    d.text((W/2,at),word,anchor='mm',font=f,fill=gold,stroke_width=1,stroke_fill=(245,191,110))
d.line((109,287,403,287),fill=gold,width=4)
# Crossed original stylized mining pick motifs.
for a,b in [((151,563),(356,366)),((365,563),(160,366))]:
    d.line((a,b),fill=(83,36,23),width=28)
    d.line((a,b),fill=gold,width=16)
d.arc((254,311,407,441),196,290,fill=gold,width=17)
d.arc((104,311,257,441),250,342,fill=gold,width=17)
d.text((W/2,644),'EST. 1887',anchor='mm',font=ImageFont.truetype(font,34),fill=gold)
# abrasion and cloth wear, especially at border.
ar=np.array(im,dtype=np.float32);weather=gaussian_filter(rng.random((H,W)),1.0);ar*=np.clip(.77+.40*weather[:,:,None],.80,1.05)
Image.fromarray(np.uint8(np.clip(ar,0,255))).save(A/'copper_banner.jpg',quality=95)
# Original depot announcement, distressed paper, not a copied real poster.
W,H=512,640
y,x=np.indices((H,W));v=np.array([206,172,119.])+rng.normal(0,2.4,(H,W,1))-15*((x-W/2)**2/(W/2)**2)[:,:,None]
im=Image.fromarray(np.uint8(np.clip(v,0,255)));d=ImageDraw.Draw(im)
d.rectangle((26,28,W-26,H-28),outline=(87,53,35),width=6)
for at,word,px in [(77,'COPPER',61),(140,'CROSSING',58),(229,'RAIL DEPOT',41),(451,'SUPPLIES',44),(510,'OPEN DAILY',31),(565,'1887',35)]:
    d.text((W/2,at),word,anchor='mm',font=ImageFont.truetype(font,px),fill=(82,48,30))
d.rounded_rectangle((98,278,416,404),radius=10,outline=(100,59,32),width=4)
d.line((120,370,392,370),fill=(100,59,32),width=8)
d.line((146,349,192,303,244,349,295,312,368,349),fill=(100,59,32),width=7)
im.save(A/'copper_poster.jpg',quality=94)
