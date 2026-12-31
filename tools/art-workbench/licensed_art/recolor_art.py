"""Recolor the CC0 artist's paint atlas while preserving baked wear detail."""
from PIL import Image
import numpy as np
from pathlib import Path
import sys
p=Path(sys.argv[-1])/'maps'
im=Image.open(p/'paint_Base_Color.png').convert('RGB')
hsv=np.asarray(im.convert('HSV')).copy().astype(float)
h,s,v=np.moveaxis(hsv,-1,0);sat=s/255;bright=v/255
for name,yh,ys,ym,th,ts,tm in [('steel',143,.20,.63,150,.27,.68),('olive',45,.46,.70,145,.24,.63)]:
 yellow=((h>18)&(h<54))*(sat>.13)*(bright>.16);turq=((h>65)&(h<135))*(sat>.12)*(bright>.16)
 out=hsv.copy()
 out[...,0]=np.where(yellow,yh,np.where(turq,th,h))
 out[...,1]=np.where(yellow,ys*s,np.where(turq,ts*s,s))
 out[...,2]=np.where(yellow,ym*v,np.where(turq,tm*v,v))
 Image.fromarray(np.uint8(np.clip(out,0,255)),mode='HSV').convert('RGB').save(p/f'paint_{name}_Base_Color.png')
