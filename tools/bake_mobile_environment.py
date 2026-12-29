"""Bake the project's own terrain blend and procedural sky into single-sample textures."""
from pathlib import Path
import numpy as np
from PIL import Image
A=Path(__file__).resolve().parents[1]/"assets"
def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)
def sampled(path,x,z,rate):
    src=np.asarray(Image.open(path).convert("RGB").resize((512,512),Image.Resampling.LANCZOS),dtype=np.float32)/255
    return src[(z*rate*512).astype(np.int32)%512,(x*rate*512).astype(np.int32)%512]
W=3072; H=3072
x=np.linspace(-27,27,W,dtype=np.float32)[None,:]
out=np.empty((H,W,3),np.uint8)
for start in range(0,H,128):
    z=np.linspace(-33,33,H,dtype=np.float32)[start:start+128,None]
    sand=sampled(A/"frontier_sand.jpg",x,z,.36)
    bricks=sampled(A/"plaza_bricks.jpg",x,z,.52)
    dust=sampled(A/"frontier_sand.jpg",x,z,.068)[:,:,0]
    coarse=sampled(A/"frontier_sand.jpg",x,z,1.1)[:,:,0]
    center=1-smooth(4,7.5,np.abs(x)+(dust-.5)*3.2)
    plaza=.73+.27*(1-smooth(6,20,np.abs(z)+(dust-.5)*3.3))
    track=1-smooth(1.7,3.1,np.abs(np.abs(x)-18)+(dust-.5)*1.8)
    edge=1-smooth(.7,2.5,np.abs(np.abs(x)-7.2)+(dust-.5))
    paved=np.clip(center*plaza+edge*.55+track*.42,0,1)[:,:,None]
    s=sand*np.array([1.08,1,.89])*(.77+.36*coarse[:,:,None])
    b=bricks*np.array([1.18,1.08,.97])
    out[start:start+len(z)]=np.clip((s*(1-paved)+b*paved)*255,0,255).astype(np.uint8)
Image.fromarray(out).save(A/"frontier_ground_baked.jpg",quality=88,subsampling=0,optimize=True)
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
base=np.array([.79,.79,.70])+(np.array([.18,.44,.74])-np.array([.79,.79,.70]))*np.power(y,.41)[:,:,None]
cloud=np.array([.78,.79,.82])+(np.array([1,.97,.91])-np.array([.78,.79,.82]))*smooth(.49,.69,f)[:,:,None]
mask=(smooth(.48,.71,f)*smooth(.015,.25,y)*.90)[:,:,None]
base=base*(1-mask)+cloud*mask
lower=np.array([.55,.43,.31])+(np.array([.79,.79,.70])-np.array([.55,.43,.31]))*smooth(-.25,0,ey)[:,:,None]
base=np.where((ey<0)[:,:,None],lower,base)
# Godot's previous sky shader was linear; store converted sRGB panorama.
rgb=np.clip(np.where(base<=.0031308,12.92*base,1.055*np.power(base,1/2.4)-.055),0,1)
Image.fromarray((rgb*255).astype(np.uint8)).save(A/"frontier_sky_baked.jpg",quality=92,optimize=True)
