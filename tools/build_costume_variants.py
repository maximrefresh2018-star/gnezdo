"""Original costume variants for the CC0 rigged ranger assets.
Preserves the existing animation accessors and inverse bind matrices. Extends the
single skinned primitive with original lightweight gear and remaps textures to
leave a 128px palette strip for that gear. No external model/texture dependencies.
Usage: python build_costumes.py SOURCE_ASSET_DIR OUTPUT_ASSET_DIR
"""
import json,struct,io,sys,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
SRC,OUT=map(Path,sys.argv[1:3]);OUT.mkdir(exist_ok=True,parents=True)
N=1024;H=896
W=1024
SW=['navy','teal','ochre','tan','cream','black','steel','glass','darkteal','leather','hair','hairlight']
PAL_A=[(43,53,68),(25,112,130),(193,128,40),(152,118,83),(205,188,155),(31,36,40),(130,149,153),(245,169,42),(20,89,102),(102,68,47),(52,34,26),(80,51,36)]
PAL_B=[(48,55,66),(188,73,30),(211,145,52),(156,109,77),(220,183,147),(32,37,43),(137,148,155),(248,185,56),(125,50,23),(110,65,43),(52,34,26),(80,51,36)]
TYPES={5126:'<f4',5123:'<u2',5121:'u1',5125:'<u4'}
DIM={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def read(p):
 r=p.read_bytes();n,t=struct.unpack_from('<II',r,12);j=json.loads(r[20:20+n]);k,t=struct.unpack_from('<II',r,20+n);return j,bytearray(r[28+n:28+n+k])
def ar(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];return np.frombuffer(b,dtype=TYPES[a['componentType']],count=a['count']*DIM[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,DIM[a['type']]).copy()
def get_image(j,b,name):
 v=j['bufferViews'][next(a['bufferView'] for a in j['images'] if name in a['name'])]
 return Image.open(io.BytesIO(b[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']])).convert('RGB')
def write_glb(path,j,b):
 j['buffers'][0]['byteLength']=len(b);s=json.dumps(j,separators=(',',':')).encode();s+=b' '*((-len(s))%4);b+=b'\0'*((-len(b))%4)
 path.write_bytes(struct.pack('<III',0x46546c67,2,28+len(s)+len(b))+struct.pack('<II',len(s),0x4e4f534a)+s+struct.pack('<II',len(b),0x004e4942)+b)
def append(j,b,data,target=None):
 b.extend(b'\0'*((-len(b))%4));i=len(j['bufferViews']);v={'buffer':0,'byteOffset':len(b),'byteLength':len(data)}
 if target:v['target']=target
 j['bufferViews'].append(v);b.extend(data);return i
def uvmap(p,uv,idx):
 xyz=np.zeros((N,N,3),np.float32);filled=np.zeros((N,N),bool)
 pts=uv*N-.5
 for tri in idx:
  u=pts[tri];x0=max(0,int(np.ceil(u[:,0].min())));x1=min(N-1,int(np.floor(u[:,0].max())));y0=max(0,int(np.ceil(u[:,1].min())));y1=min(N-1,int(np.floor(u[:,1].max())))
  if x0>x1 or y0>y1:continue
  e,f=u[1]-u[0],u[2]-u[0];den=e[0]*f[1]-e[1]*f[0]
  if abs(den)<1e-8:continue
  xx,yy=np.meshgrid(np.arange(x0,x1+1)-u[0,0],np.arange(y0,y1+1)-u[0,1])
  a=(xx*f[1]-yy*f[0])/den;c=(e[0]*yy-e[1]*xx)/den;m=(a>=-.001)&(c>=-.001)&(a+c<=1.001)
  v=xyz[y0:y1+1,x0:x1+1];v[m]=(p[tri[0]]+(p[tri[1]]-p[tri[0]])*a[...,None]+(p[tri[2]]-p[tri[0]])*c[...,None])[m]
  filled[y0:y1+1,x0:x1+1]|=m
 d,inds=distance_transform_edt(~filled,return_indices=True);xyz=xyz[tuple(inds)];return xyz,filled
def smoothstep(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def atlas(im,xyz,s,team):
 a=np.asarray(im,dtype=np.float32);r,g,b=np.moveaxis(a,-1,0);x,y,z=np.moveaxis(xyz,-1,0);ax=np.abs(x)
 lum=.2126*r+.7152*g+.0722*b
 pal=np.array(PAL_A if team=='a' else PAL_B,float)
 # Cloth seams/creases and original panel stitching survive in a restrained luminance remap.
 rng=np.random.default_rng(17)
 noise=rng.normal(0,1.0,(N,N))
 yy,xx=np.indices((N,N))
 weave=.8*np.sin(xx*math.pi)+.8*np.cos(yy*math.pi)
 if s=='f':
  # CC0 female olive woven jacket vs khaki webbing and armor.
  khaki=smoothstep(6,22,r-g)*smoothstep(15,38,r-b)
  upper=smoothstep(.91,1.025,y)
  torso=np.clip(1-smoothstep(.145,.225,ax),0,1)
  boot=1-smoothstep(.18,.26,y)
  knee=np.exp(-((y-.49)/.105)**6)*smoothstep(.02,.095,z)
  helm=smoothstep(1.56,1.60,y)
  skin=smoothstep(13,29,r-g)*smoothstep(45,95,r)
  skin*=np.maximum(smoothstep(.35,.40,ax),smoothstep(1.40,1.47,y)*(1-helm))
  hair=(1-smoothstep(50,82,lum))*smoothstep(1.41,1.47,y)*(1-helm)
  # Dark blue pants, teal/ochre jacket, darker central vest; split the same original UV into readable costume parts.
  cloth=np.broadcast_to(pal[0],a.shape).copy()
  upper_color=pal[1]*(1-torso[...,None]*.35)+pal[8]*torso[...,None]*.35
  cloth=cloth*(1-upper[...,None])+upper_color*upper[...,None]
  trim=pal[3]*(1-upper[...,None])+(pal[2]*.78+pal[9]*.22)*upper[...,None]
  w=khaki*(.42+.29*upper)
  cloth=cloth*(1-w[...,None])+trim*w[...,None]
  # Belt, knee guards and leather boots.
  belt=np.exp(-((y-.975)/.038)**6)*(1-smoothstep(.16,.20,ax))
  for mask,p in [(belt,pal[9]),(knee*.82,pal[5]),(boot,pal[9]),(helm,pal[1])]:
   cloth=cloth*(1-mask[...,None])+p*mask[...,None]
  # Contrasting diagonal team stripe across thighs and sleeve armband.
  band=(1-smoothstep(.016,.028,np.abs(y-(.65+.15*(ax-.15))))) * smoothstep(.09,.14,ax)*(1-smoothstep(.23,.28,ax))
  arm_band=(1-smoothstep(.018,.030,np.abs(y-1.225)))*smoothstep(.20,.26,ax)*(1-smoothstep(.34,.38,ax))
  mask=np.maximum(band,arm_band)*.91
  cloth=cloth*(1-mask[...,None])+pal[1]*mask[...,None]
  shading=(lum/100)**.78
  c=cloth*shading[...,None]+(noise+weave)[...,None]
  # Preserve original face and hair rather than recolor them as fabric.
  face_zone=smoothstep(1.445,1.47,y)*(1-smoothstep(1.56,1.585,y))
  # Head UV islands include facial detail, ears and rear hair. Preserve original texture in this region.
  preserve=np.maximum(np.maximum(skin,hair),face_zone)
  c=c*(1-preserve[...,None])+a*preserve[...,None]
 else:
  upper=smoothstep(1.025,1.115,y)
  shoulder=smoothstep(.16,.28,ax)*smoothstep(1.25,1.36,y)
  boots=1-smoothstep(.22,.31,y)
  knee=np.exp(-((y-.51)/.095)**6)*smoothstep(.01,.085,z)
  bright=smoothstep(45,105,lum)
  # Sand cargo trousers / navy knee protection, a teal armored jacket with sand sleeves.
  pants=pal[3]*.84+pal[0]*.16
  c=np.broadcast_to(pants,a.shape).copy()
  jacket=np.broadcast_to(pal[1],a.shape).copy()
  center=(1-smoothstep(.115,.18,ax))*smoothstep(.065,.11,z)
  jacket=jacket*(1-(center*.35)[...,None])+pal[8]*(center*.35)[...,None]
  jacket=jacket*(1-(shoulder*.35)[...,None])+pal[4]*(shoulder*.35)[...,None]
  c=c*(1-upper[...,None])+jacket*upper[...,None]
  belt=np.exp(-((y-1.01)/.045)**6)*(1-smoothstep(.175,.23,ax))
  for mask,p in [(knee*.9,pal[0]),(belt,pal[9]),(boots,pal[5])]:
   c=c*(1-mask[...,None])+p*mask[...,None]
  # Cybernetic forearm plates remain graphite + weathered off-white, not bright silver.
  forearm=smoothstep(.34,.41,ax)*(1-smoothstep(1.25,1.36,y))
  c=c*(1-(forearm*bright)[...,None])+pal[6]*(forearm*bright)[...,None]
  # Body atlas team trim and ochre sleeve cord.
  original_teal=smoothstep(18,40,g-r)*smoothstep(5,23,b-r)
  c=c*(1-original_teal[...,None])+pal[2]*original_teal[...,None]
  skin=smoothstep(21,39,r-g)*smoothstep(5,18,r-b)*smoothstep(58,105,r)
  skin*=np.maximum(smoothstep(1.57,1.62,y),smoothstep(.44,.51,ax))
  face=smoothstep(1.59,1.65,y)
  # Avoid making hair or eye housing into fabric: original face, warmer realistic hair.
  shading=np.clip((lum/38)**.53,.30,1.35)
  c=c*shading[...,None]+(noise+weave)[...,None]
  c=c*(1-face[...,None])+a*face[...,None]
  c=c*(1-skin[...,None])+a*skin[...,None]
 return Image.fromarray(np.uint8(np.clip(c,0,255)))
def atlas_strip(im,pal,kind='color'):
 out=Image.new('RGB',(W,N));out.paste(im.resize((W,H),Image.Resampling.LANCZOS),(0,0))
 arr=np.array(out,dtype=np.uint8);rng=np.random.default_rng(123)
 for i in range(len(SW)):
  # two rows of six 128px swatches; all geometry UVs stay well inside border.
  # x span 160px, y span 64. Reserve the strip for artist material variations.
  x0=i%6*170;y0=H+i//6*64;x1=x0+170;y1=y0+64
  if kind=='color':
   px,py=np.meshgrid(np.arange(170),np.arange(64))
   t=1+.025*np.cos(px*.10)+.045*np.cos(py*.20)+rng.normal(0,.018,px.shape)
   v=np.array(pal[i],float)[None,None,:]*t[...,None]
  elif kind=='normal':
   # Very subtle brushed/weave surface on hard and fabric materials.
   v=np.tile(np.array([128,128,255],float),(64,170,1));v[:,:,0]+=rng.normal(0,1,(64,170));v[:,:,1]+=rng.normal(0,1,(64,170))
  else:
   metal=165 if SW[i]=='steel' else 0
   rough=85 if SW[i]=='glass' else (144 if SW[i]=='steel' else 220)
   v=np.tile([255,rough,metal],(64,170,1))
  arr[y0:y1,x0:x1]=np.uint8(np.clip(v,0,255))
 return Image.fromarray(arr)

class Gear:
 def __init__(self,j):
  self.js=j;self.p=[];self.n=[];self.uv=[];self.j=[];self.w=[];self.idx=[]
  self.joints={j['nodes'][v]['name']:i for i,v in enumerate(j['skins'][0]['joints'])}
 def vertex(self,p,n,c,bone,u=.5,v=.5):
  i=SW.index(c);uu=(i%6*170+22+126*u)/1024;vv=(H+i//6*64+14+36*v)/1024
  k=len(self.p);self.p.append(p);self.n.append(n);self.uv.append((uu,vv));self.j.append((self.joints[bone],0,0,0));self.w.append((1,0,0,0));return k
 def box(self,center,size,r,color,bone,rot=0,front=None,back=None):
  # 4x4 grid on each side, rounded bevel with continuous normals.
  c=np.array(center);half=np.array(size)*.5;r=min(r,min(half)*.9);q=np.array([[math.cos(rot),-math.sin(rot),0],[math.sin(rot),math.cos(rot),0],[0,0,1]])
  for axis in range(3):
   a=(axis+1)%3;b=(axis+2)%3
   for sign in [-1,1]:
    ind=np.zeros((4,4),int);ca=color
    if axis==2:ca=(front if sign==1 else back) or color
    for iy,v in enumerate([-1,-.78,.78,1]):
     for ix,u in enumerate([-1,-.78,.78,1]):
      pt=np.zeros(3);pt[axis]=half[axis]*sign;pt[a]=u*half[a];pt[b]=v*half[b]
      core=np.minimum(np.maximum(pt,-half+r),half-r);nn=pt-core;nn/=np.linalg.norm(nn);pt=core+nn*r
      ind[iy,ix]=self.vertex(c+q@pt,q@nn,ca,bone,ix/3,iy/3)
    for y in range(3):
     for x in range(3):
      tr=[ind[y,x],ind[y,x+1],ind[y+1,x+1],ind[y+1,x]]
      if sign<0:tr=tr[::-1]
      self.idx.extend([tr[0],tr[1],tr[2],tr[0],tr[2],tr[3]])
 def ellipsoid(self,center,radii,color,bone,segments=12,rings=8,theta0=0,theta1=math.pi):
  c=np.array(center);r=np.array(radii);grid=[]
  for j in range(rings+1):
   t=theta0+(theta1-theta0)*j/rings;row=[]
   for i in range(segments+1):
    p=2*math.pi*i/segments
    n=np.array([math.sin(t)*math.cos(p),math.cos(t),math.sin(t)*math.sin(p)])
    nn=n/r;nn/=np.linalg.norm(nn)
    row.append(self.vertex(c+n*r,nn,color,bone,i/segments,j/rings))
   grid.append(row)
  for j in range(rings):
   for i in range(segments):
    a,b,c,d=grid[j][i],grid[j][i+1],grid[j+1][i+1],grid[j+1][i]
    self.idx.extend([a,b,c,a,c,d])
 def strand(self,points,radii,color,bone,segments=8):
  # Parallel-transport frames along curved sweep: a rounded, tapered sculpted hair tuft.
  points=np.array(points,float);rows=[]
  for i,p in enumerate(points):
   tangent=points[min(i+1,len(points)-1)]-points[max(i-1,0)];tangent/=np.linalg.norm(tangent)
   u=np.cross(tangent,[0,1,0]);u/=np.linalg.norm(u);v=np.cross(tangent,u)
   row=[]
   for j in range(segments):
    t=2*math.pi*j/segments;n=u*math.cos(t)+v*math.sin(t)
    row.append(self.vertex(p+n*radii[i],n,color,bone,j/segments,i/(len(points)-1)))
   rows.append(row)
  for i in range(len(rows)-1):
   for j in range(segments):
    k=(j+1)%segments;a,b,c,d=rows[i][j],rows[i][k],rows[i+1][k],rows[i+1][j]
    self.idx.extend([a,b,c,a,c,d])
 def panel(self,pts,c,bone):
  pts=np.array(pts);n=np.cross(pts[1]-pts[0],pts[2]-pts[0]);n/=np.linalg.norm(n)
  ids=[self.vertex(p,n,c,bone,(i%2),int(i/2)%2) for i,p in enumerate(pts)]
  for i in range(1,len(ids)-1):self.idx.extend([ids[0],ids[i],ids[i+1]])
 def build(self,s):
  f=s=='f'
  h=1.245 if f else 1.355;z=-.178 if f else -.17;w=.285 if f else .34
  # Rounded compact canvas field pack, broad dark frame / colored shell; padded body, flap,
  # two webbing straps and a stamped ochre insignia. All pieces one skinned primitive.
  self.box((0,h,z-.022),(w+.014,.31,.14),.036,'navy','Spine02')
  self.box((0,h+.025,z-.090),(w*.88,.226,.066),.027,'teal','Spine02',back='darkteal')
  self.box((0,h+.135,z-.066),(w*.89,.081,.081),.023,'teal','Spine02')
  self.box((0,h-.092,z-.095),(w*.82,.07,.062),.016,'leather','Spine02')
  for side in [-1,1]:
   self.box((side*w*.27,h+.007,z-.13),(.032,.27,.020),.005,'navy','Spine02')
   self.box((side*w*.27,h-.05,z-.145),(.042,.044,.015),.004,'steel','Spine02')
   self.box((side*w*.52,h-.015,z-.027),(.051,.17,.071),.014,'tan','Spine02')
  # rear insignia as two diagonal chevrons on pack; original Copper Crossing crest.
  # Three small low-profile panels are rigidly weighted to same spine.
  zz=z-.145
  self.panel([(-.058,h+.048,zz),(-.01,h+.077,zz),(.058,h+.048,zz),(.04,h+.022,zz),(-.01,h+.044,zz),(-.045,h+.022,zz)],'ochre','Spine02')
  # boot/leg shape unchanged to preserve measured planted contact.
  if f:
   # Helmet has compact goggles with amber lenses and a dark elastic band.
   # Rigid to head; lenses displaced above eyes, no face occlusion.
   self.box((0,1.615,.118),(.168,.049,.043),.012,'navy','Head')
   for side in [-1,1]:
    self.box((side*.044,1.615,.148),(.071,.041,.023),.009,'ochre','Head')
    self.box((side*.044,1.616,.162),(.052,.025,.009),.006,'glass','Head')
   self.box((0,1.625,.167),(.019,.011,.007),.002,'steel','Head')
   # Distinct ponytail silhouette with two flowing tapered outer locks. The underlying
   # CC0 bun is retained to avoid opening holes in the existing welded head mesh.
   self.strand([(0,1.535,-.15),(0,1.568,-.208),(.012,1.565,-.25),(.022,1.536,-.287),(.025,1.49,-.302),(.018,1.45,-.294)],[.040,.047,.043,.036,.025,.004],'hairlight','Head')
   self.strand([(-.028,1.539,-.183),(-.035,1.563,-.226),(-.041,1.547,-.271),(-.033,1.506,-.30),( -.028,1.47,-.315)],[.020,.022,.019,.013,.002],'hair','Head')
   self.strand([(.028,1.539,-.177),(.036,1.562,-.219),(.046,1.547,-.265),(.051,1.505,-.293),(.047,1.47,-.302)],[.021,.021,.019,.013,.002],'hairlight','Head')
   self.ellipsoid((0,1.558,-.207),(.048,.023,.049),'teal','Head',12,5)
   # Hip canister distinct from male silhouette, secured at belt.
   self.box((-.185,.942,-.045),(.066,.112,.065),.014,'steel','Hips')
   self.box((-.185,.979,-.045),(.076,.025,.077),.007,'navy','Hips')
   self.box((-.185,.925,-.045),(.074,.023,.076),.005,'teal','Hips')
  else:
   # Soft patrol cap: rounded upper dome, ochre seam, projecting curved brim.
   # Original CC0 bald head remains underneath; front brim sits above eyebrow.
   self.ellipsoid((0,1.746,-.015),(.109,.083,.112),'teal','Head',16,8,0,math.pi*.62)
   self.ellipsoid((0,1.733,-.016),(.114,.025,.116),'navy','Head',16,4)
   self.ellipsoid((0,1.741,.088),(.108,.013,.112),'darkteal','Head',16,5)
   self.box((0,1.768,.091),(.05,.032,.015),.006,'ochre','Head')
   # Field pouch on one side, both silhouettes differ in equipment layout.
   self.box((.198,1.02,-.026),(.085,.135,.073),.017,'leather','Hips')
   self.box((.198,1.063,.009),(.085,.049,.032),.009,'tan','Hips')
   self.box((.198,1.041,.027),(.033,.031,.011),.005,'steel','Hips')
  return self

def jpeg(im,quality=94):
 f=io.BytesIO();im.save(f,format='JPEG',quality=quality,subsampling=0,optimize=True);return f.getvalue()

def process(s):
 j,b=read(SRC/f'ranger_{s}.glb');prim=j['meshes'][0]['primitives'][0];attrs=prim['attributes']
 arrays={k:ar(j,b,i) for k,i in attrs.items()};idx=ar(j,b,prim['indices']).reshape(-1)
 if len(idx)//3 not in (14099,37498,37500):raise ValueError('Use an original grounded mesh, not an already-costumed output')
 xyz,filled=uvmap(arrays['POSITION'],arrays['TEXCOORD_0'],idx.reshape(-1,3))
 orig=get_image(j,b,'basecolor');normal=get_image(j,b,'normal');mr=get_image(j,b,'metallic')
 for team,pal in [('a',PAL_A),('b',PAL_B)]:
  a=atlas_strip(atlas(orig,xyz,s,team),pal)
  a.save(OUT/f'ranger_{s}_{team}.jpg',quality=94,subsampling=0,optimize=True)
  if team=='a':color=a
 nt=atlas_strip(normal,PAL_A,'normal');mt=atlas_strip(mr,PAL_A,'metallic')
 # Existing textures and mesh are remapped into the 896px upper atlas. Gear UV occupies strip.
 arrays['TEXCOORD_0'][:,1]*=H/N
 gear=Gear(j).build(s)
 g={'POSITION':gear.p,'NORMAL':gear.n,'TEXCOORD_0':gear.uv,'JOINTS_0':gear.j,'WEIGHTS_0':gear.w}
 start=len(arrays['POSITION'])
 for name,x in arrays.items():
  full=np.concatenate([x,np.array(g[name],dtype=x.dtype)],axis=0)
  i=attrs[name];acc=j['accessors'][i];acc['bufferView']=append(j,b,full.tobytes(),34962);acc['count']=len(full)
  if name=='POSITION':acc['min']=full.min(0).tolist();acc['max']=full.max(0).tolist()
  acc.pop('byteOffset',None)
 full=np.concatenate([idx,np.array(gear.idx,dtype=np.uint32)+start]).astype(np.uint16)
 i=prim['indices'];acc=j['accessors'][i];acc['bufferView']=append(j,b,full.tobytes(),34963);acc['count']=len(full);acc.pop('byteOffset',None)
 for i in j['images']:
  im=normal
  if 'basecolor' in i['name']:im=color
  elif 'metallic' in i['name']:im=mt
  elif 'normal' in i['name']:im=nt
  encoded=jpeg(im);i['bufferView']=append(j,b,encoded);i['mimeType']='image/jpeg'
  (OUT/f"ranger_{s}_{i['name']}.jpg").write_bytes(encoded)
 # Compact only live buffer views; unreferenced old mesh and atlas data removed.
 live=set(a['bufferView'] for a in j['accessors'])|set(i['bufferView'] for i in j['images'])
 newb=bytearray();newv=[];remap={}
 for k,v in enumerate(j['bufferViews']):
  if k not in live:continue
  off=v.get('byteOffset',0);length=v['byteLength'];newb.extend(b'\0'*((-len(newb))%4));remap[k]=len(newv);vv=dict(v);vv['byteOffset']=len(newb);newv.append(vv);newb.extend(b[off:off+length])
 for a in j['accessors']+j['images']:a['bufferView']=remap[a['bufferView']]
 j['bufferViews']=newv
 # Opaque original material: no additional draw call. Gear follows exact existing acting skeleton.
 j['materials'][0]['doubleSided']=True
 write_glb(OUT/f'ranger_{s}.glb',j,newb)
 print(s,'triangles',len(full)//3,'vertices',start+len(gear.p),'joints',len(gear.joints),'added tris',len(gear.idx)//3)
for s in 'fm':process(s)
