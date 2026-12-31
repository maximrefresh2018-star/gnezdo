"""Original repeatable fabric maps for the character's knitted wrist cuffs."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter
p=Path(__file__).parent/'hands';p.mkdir(exist_ok=True)
n=512
rng=np.random.default_rng(108)
y,x=np.mgrid[0:n,0:n]/n
# Fine vertical ribs, interlaced threads and a very restrained cross weave.
rib=(.5+.5*np.cos(2*np.pi*20*x))**2.5
warp=(.5+.5*np.cos(2*np.pi*100*x+.38*np.sin(2*np.pi*82*y)))
weft=(.5+.5*np.cos(2*np.pi*82*y+np.pi*(np.cos(2*np.pi*100*x)>0)))
fuzz=rng.normal(0,.028,(n,n))
height=.64*rib+.14*warp+.17*weft+fuzz
# Dark woven graphite, not smooth glossy polymer.
v=.82+.17*rib+.045*warp+.025*weft+.10*fuzz
base=np.clip(v[...,None]*np.array([49.,53.,54.])[None,None,:],0,255).astype('uint8')
Image.fromarray(base).save(p/'character_cuff_color.png')
dx=(np.roll(height,-1,1)-np.roll(height,1,1))*.55
dy=(np.roll(height,-1,0)-np.roll(height,1,0))*.55
norm=np.stack([-dx,-dy,np.ones_like(height)],axis=-1);norm/=np.linalg.norm(norm,axis=-1,keepdims=True)
Image.fromarray(np.rint((norm*.5+.5)*255).astype('uint8')).save(p/'character_cuff_normal.png')
rough=np.clip(222-19*rib+3*fuzz,0,255).astype('uint8')
orm=np.stack([np.full_like(rough,255),rough,np.zeros_like(rough)],axis=-1)
Image.fromarray(orm).save(p/'character_cuff_orm.png')
print("CUFF_MAPS_READY",n,n)
