from pathlib import Path
import numpy as np
from PIL import Image
A=Path(__file__).resolve().parents[1]/"assets"
def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)
# Equirectangular sky: an original deterministic procedural image, not a fetched panorama.
W,H=2048,1024
lon=np.linspace(0,2*np.pi,W,endpoint=False,dtype=np.float32)[None,:]
lat=np.linspace(0,np.pi,H,dtype=np.float32)[:,None]
ey=np.cos(lat); y=np.maximum(ey,0)
ex=np.sin(lat)*np.cos(lon); ez=np.sin(lat)*np.sin(lon)
def hash2(x,z):
    a=np.sin(x*12.9898+z*78.233)*43758.5453
    return a-np.floor(a)
def noise(x,z):
    ix=np.floor(x); iz=np.floor(z)
    fx=x-ix; fz=z-iz
    fx=fx*fx*(3-2*fx); fz=fz*fz*(3-2*fz)
    return (hash2(ix,iz)*(1-fx)+hash2(ix+1,iz)*fx)*(1-fz)+(hash2(ix,iz+1)*(1-fx)+hash2(ix+1,iz+1)*fx)*fz
px=ex/np.maximum(y+.16,.17)*1.8+12.4
pz=ez/np.maximum(y+.16,.17)*1.8+2.8
f=np.zeros((H,W),np.float32); a=.5
for i in range(5):
    f+=a*noise(px,pz);px*=2.02;pz*=2.02;a*=.49
base=np.array([.54,.66,.82])+(np.array([.075,.245,.57])-np.array([.54,.66,.82]))*np.power(y,.50)[:,:,None]
cloud=np.array([.71,.75,.80])+(np.array([.90,.92,.95])-np.array([.71,.75,.80]))*smooth(.49,.69,f)[:,:,None]
mask=(smooth(.48,.71,f)*smooth(.015,.25,y)*.90)[:,:,None]
base=base*(1-mask)+cloud*mask
lower=np.array([.55,.43,.31])+(np.array([.54,.66,.82])-np.array([.55,.43,.31]))*smooth(-.25,0,ey)[:,:,None]
base=np.where((ey<0)[:,:,None],lower,base)
# Godot's previous sky shader was linear; store converted sRGB panorama.
rgb=np.clip(np.where(base<=.0031308,12.92*base,1.055*np.power(base,1/2.4)-.055),0,1)
Image.fromarray((rgb*255).astype(np.uint8)).save(A/"frontier_sky_baked.jpg",quality=94,optimize=True)
