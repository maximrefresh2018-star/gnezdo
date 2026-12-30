"""Recreate original painted-plank relief used in the Unity-only art transfer."""
from pathlib import Path
from PIL import Image, ImageFilter
import numpy as np
assets=Path(__file__).resolve().parents[1]/'assets'
source=Image.open(assets/'premium_teal.jpg').convert('L').resize((512,512)).filter(ImageFilter.GaussianBlur(.65))
h=np.asarray(source,dtype=np.float32)/255.
dx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*1.6
dy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*1.6
n=np.stack([-dx,dy,np.ones_like(h)],axis=-1)
n/=np.linalg.norm(n,axis=-1,keepdims=True)
Image.fromarray(np.uint8(np.clip((n*.5+.5)*255,0,255))).save(assets/'unity-art/teal_planks_normal.jpg',quality=93,subsampling=0)
