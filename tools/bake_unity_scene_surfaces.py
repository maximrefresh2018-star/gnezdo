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

# Distinct aged pale timber against deep teal walls. Preserve wood rings and
# add restrained worn gray grain instead of giving every surface orange paint.
from PIL import ImageEnhance
raw=Image.open(assets/'premium_trim.jpg').convert('RGB').resize((768,768),Image.Resampling.LANCZOS)
rgb=np.asarray(raw,dtype=np.float32)/255
lum=rgb@np.array([.2126,.7152,.0722],dtype=np.float32)
grain=lum-np.asarray(raw.convert('L').filter(ImageFilter.GaussianBlur(2.4)),dtype=np.float32)/255
tone=np.clip(.69+(lum-np.mean(lum))*1.40+grain*.32,0,1)
pale=np.stack([tone*1.08,tone*1.025,tone*.94],axis=-1)
finish=np.clip(pale*.83+rgb*.17,0,1)
Image.fromarray(np.uint8(finish*255),'RGB').save(assets/'unity-art/weathered_trim_color.jpg',quality=92,subsampling=0)

# Grayscale palette base for original optional decorative finishes.
source=Image.open(assets/'unity-art/copper_color.jpg').convert('L')
grain=np.asarray(source,dtype=np.float32)/255.
neutral=np.clip(.76+(grain-np.mean(grain))*1.23,0,1)
Image.fromarray(np.uint8(np.repeat(neutral[:,:,None],3,axis=2)*255),'RGB').save(assets/'unity-art/field_finish_color.jpg',quality=92,subsampling=0)
