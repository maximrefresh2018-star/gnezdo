"""Original stylized amber saloon window material: interior depth and reflections."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter
A=Path(__file__).resolve().parents[1]/'assets';n=512
y,x=np.indices((n,n),dtype=np.float32);u=x/n;v=y/n
rng=np.random.default_rng(1287)
base=np.zeros((n,n,3),np.float32)+np.array([49.,35.,23.])
# A deep dark room with several softly reflected amber lamps.
for cx,cy,r in [(0.23,.54,.24),(.64,.42,.18),(.81,.66,.13)]:
 glow=np.exp(-((u-cx)**2+(v-cy)**2)/r**2)
 base+=glow[:,:,None]*np.array([82,42,12])
# Faint architectural reflection and a cooler angled glass highlight.
ribbon=np.exp(-((u-.24-.16*(1-v))/.038)**2)*.24
ribbon+=np.exp(-((u-.77+.09*v)/.021)**2)*.16
base+=ribbon[:,:,None]*np.array([48,77,92])
# A very subtle shelf silhouette prevents the glass from looking like a flat yellow panel.
for yy in [.34,.65]:
 m=np.exp(-((v-yy)/.012)**2)
 base-=m[:,:,None]*np.array([14,11,7])
base+=rng.normal(0,1.3,(n,n,1))
edge=np.clip((1-.18*((u-.5)**2+(v-.5)**2)*4),.50,1)
base*=edge[:,:,None]
Image.fromarray(np.uint8(np.clip(base,0,255))).filter(ImageFilter.GaussianBlur(.35)).save(A/'premium_window_glass_v2.jpg',quality=94)
