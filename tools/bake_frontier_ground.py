"""Generate original world-space ground lighting and low-tier albedo.
Layout derives from actual project collision and visual contact geometry;
the source colors are the project's original/credited CC0 textures.
Rebuild: godot --headless --path . -- --dump-light-layout
then python tools/bake_frontier_ground.py
"""
from pathlib import Path
import math,json
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
from scipy.ndimage import gaussian_filter
A=Path(__file__).resolve().parents[1]/'assets'
D=json.loads(Path(__file__).with_name('frontier_light_layout.json').read_text())
xmin,zmin,xmax,zmax=D['world_bounds'];W,H=1024,1252
def pix(pt):return ((pt[0]-xmin)/(xmax-xmin)*(W-1),(pt[1]-zmin)/(zmax-zmin)*(H-1))
def corners(cx,cz,w,d,yaw):
 a=math.radians(yaw);c,s=math.cos(a),math.sin(a)
 return [(cx+c*x+s*z,cz-s*x+c*z) for x,z in [(-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2)]]
def hull(points):
 pts=sorted(set(points))
 def cross(o,a,b):return (a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
 if len(pts)<3:return pts
 lo=[];hi=[]
 for p in pts:
  while len(lo)>=2 and cross(lo[-2],lo[-1],p)<=0:lo.pop()
  lo.append(p)
 for p in reversed(pts):
  while len(hi)>=2 and cross(hi[-2],hi[-1],p)<=0:hi.pop()
  hi.append(p)
 return lo[:-1]+hi[:-1]
contact=Image.new('L',(W,H),0);cd=ImageDraw.Draw(contact)
shadow=Image.new('L',(W,H),0);sd=ImageDraw.Draw(shadow)
sx,sy,sz=D['sun_direction'];dx=sx/max(.05,-sy);dz=sz/max(.05,-sy)
for box in D['casters']:
 cx,cy,cz=box['center'];w,h,d=box['size'];bottom=max(0,cy-h/2);top=cy+h/2
 if top<.16 or w*d>1200 or (abs(cz)>=31.4 and d<.55 and w>40):continue
 if w*d<.06 or cy>8:continue
 pts=corners(cx,cz,w,d,box['yaw'])
 if bottom<.65:
  cd.polygon([pix(p) for p in pts],fill=185)
 # A volume's projected silhouette combines both bottom and top corners.
 # This preserves the actual sun direction, not the old inverted projection.
 swept=[(x+dx*height,z+dz*height) for x,z in pts for height in (bottom,top)]
 sd.polygon([pix(p) for p in hull(swept)],fill=255)
for b in D['contacts']:
 cx,cy,cz=b['center'];w,d=b['width'],b['depth']
 if w*d>300:continue
 cd.polygon([pix(p) for p in corners(cx,cz,w*.84,d*.84,b['yaw'])],fill=175)
contact=np.asarray(contact.filter(ImageFilter.GaussianBlur(radius=9.0)),dtype=np.float32)/255
shadow=np.asarray(shadow.filter(ImageFilter.GaussianBlur(radius=4.2)),dtype=np.float32)/255
r=np.uint8(np.clip((1-.30*contact)*255,0,255));g=np.uint8(np.clip((1-.61*shadow)*255,0,255))
Image.fromarray(np.dstack((r,g,np.full_like(r,255)))).save(A/'frontier_ground_light.png',optimize=True)
print('GROUND_LIGHT_MAP',W,H,'actual displacement',round(dx,3),round(dz,3),len(D['casters']))
# Exact shader albedo mix baked to a high-resolution texture for the adaptive
# low tier. The detail tier still uses original tiled normals and albedo.
def linear(rgb):
 return np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
def srgb(rgb):
 return np.where(rgb<=.0031308,12.92*rgb,1.055*np.maximum(rgb,0)**(1/2.4)-.055)
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def source(name):
 return linear(np.asarray(Image.open(A/name).convert('RGB'),dtype=np.float32)/255)
sand=source('premium_sand.jpg');bricks=source('plaza_bricks.jpg')
def sample(im,x,z,rate):
 h,w=im.shape[:2]
 u=(x*rate*w-.5);v=(z*rate*h-.5)
 ui=np.floor(u).astype(np.int32);vi=np.floor(v).astype(np.int32)
 fu=(u-ui)[:,:,None];fv=(v-vi)[:,:,None]
 a=im[vi%h,ui%w];b=im[vi%h,(ui+1)%w];c=im[(vi+1)%h,ui%w];d=im[(vi+1)%h,(ui+1)%w]
 return (a*(1-fu)+b*fu)*(1-fv)+(c*(1-fu)+d*fu)*fv
W=4096;H=4096
x=np.linspace(xmin,xmax,W,dtype=np.float32)[None,:]
out=np.empty((H,W,3),np.uint8)
for start in range(0,H,64):
 z=np.linspace(zmin,zmax,H,dtype=np.float32)[start:start+64,None]
 # Broadcasting to common image shape preserves exact world UV orientation.
 xx=np.broadcast_to(x,(len(z),W));zz=np.broadcast_to(z,(len(z),W))
 b=sample(bricks,xx,zz,.43)
 sand_color=sample(sand,xx,zz,.82)
 noise0=sample(sand,xx,zz,.057)[:,:,0]
 strip=1-smooth(3.3,6.9,np.abs(xx)+(noise0-.36)*5)
 plaza=1-smooth(5.0,14.0,np.abs(zz)+(noise0-.36)*4)
 edge=1-smooth(.45,1.4,np.abs(np.abs(xx)-9))
 track=1-smooth(.8,2.6,np.abs(np.abs(xx)-18))
 paved=np.clip(strip*(.55+.42*plaza)+edge*.8+track*.42,0,1)[:,:,None]
 mottling=.80+.30*sample(sand,xx,zz,.18)[:,:,1:2]
 rgb=(sand_color*np.array([1.04,.96,.87])*mottling)*(1-paved)+b*np.array([1.04,.94,.88])*paved
 out[start:start+len(z)]=np.uint8(np.clip(srgb(rgb)*255,0,255))
Image.fromarray(out).save(A/'frontier_ground_color.jpg',quality=92,subsampling=0,optimize=True)
print('GROUND_COLOR',W,H)
# Original fine-grained sandstone wall texture, derived from credited plaster
# with deterministic mineral layers and darker vertical crevices.
N=1024;rng=np.random.default_rng(433)
y,x=np.indices((N,N));base=np.asarray(Image.open(A/'frontier_wall.jpg').convert('L').resize((N,N)),dtype=np.float32)/255
coarse=gaussian_filter(rng.normal(0,1,(N,N)),11,mode='wrap');coarse/=max(coarse.std(),1e-6)
fine=gaussian_filter(rng.normal(0,1,(N,N)),1.6,mode='wrap');fine/=max(fine.std(),1e-6)
bands=.033*np.sin(y/N*2*np.pi*7+.35*np.sin(x/N*2*np.pi*3))+.028*np.cos(y/N*2*np.pi*19+.5*np.sin(x/N*2*np.pi*5))
vertical=np.maximum(0,np.cos(x/N*2*np.pi*23+.55*np.sin(y/N*2*np.pi*2))-.88)*.32
v=np.clip(.86+(base-base.mean())*.27+.035*coarse+.012*fine+bands-vertical,.58,.98)
Image.fromarray(np.uint8(np.clip(v[:,:,None]*np.array([1.03,1,.95])*255,0,255))).save(A/'sandstone_strata.jpg',quality=93)
