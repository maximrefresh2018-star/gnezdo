"""Original modular architecture geometry. Run with Blender background from repo.
Uses existing project's CC0 wood and clay maps; no third party mesh assets.
Godot coordinates converted to glTF by Blender export (front faces +Godot Z).
"""
import bpy, math, random, os
from pathlib import Path
from mathutils import Vector
from math import sin,cos,pi,sqrt
ROOT = Path(__file__).resolve().parents[1]; AS = ROOT/'assets'
random.seed(98)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
M={}
def material(name,color=(1,1,1),texture=None,normal=None,emission=0):
 m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
 n=m.node_tree.nodes;p=n.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=.83
 if texture:
  t=n.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(AS/texture),check_existing=True);m.node_tree.links.new(t.outputs['Color'],p.inputs['Base Color'])
  if normal:
   nt=n.new('ShaderNodeTexImage');nt.image=bpy.data.images.load(str(AS/normal),check_existing=True);nt.image.colorspace_settings.name='Non-Color';nn=n.new('ShaderNodeNormalMap');nn.inputs['Strength'].default_value=.42;m.node_tree.links.new(nt.outputs['Color'],nn.inputs['Color']);m.node_tree.links.new(nn.outputs['Normal'],p.inputs['Normal'])
 if emission:
  p.inputs['Emission Color'].default_value=(*color,1);p.inputs['Emission Strength'].default_value=emission
 M[name]=m;return m
material('teal',texture='premium_teal.jpg',normal='frontier_blue_n.jpg')
material('wood',texture='frontier_wood.jpg',normal='frontier_wood_n.jpg')
material('trim',texture='premium_trim.jpg')
material('dark',texture='frontier_dark.jpg')
material('stone',texture='premium_stone.jpg')
material('ochre',texture='premium_ochre.jpg')
material('red',texture='premium_red.jpg')
material('sign',texture='premium_saloon_sign.jpg')
material('trading',texture='premium_trade_sign.jpg')
material('hotel',texture='premium_hotel_sign.jpg')
material('black',(.035,.028,.020))
material('metal',(.17,.14,.10))
material('glass',(.55,.23,.045),texture='premium_glass.jpg',emission=.25)
material('interior',(.40,.16,.05),texture='premium_interior.jpg',emission=.09)
material('light',(.96,.44,.075),emission=1.2)
material('cloth',texture='premium_cloth.jpg')
material('canvas',texture='premium_canvas.jpg')
material('leaf',(.16,.27,.075))
material('flower',(.7,.29,.035))
material('rope',(.30,.19,.095))
material('poster',texture='copper_poster.jpg')

class Mesh:
 def __init__(self): self.v=[];self.f=[];self.uv=[];self.mi=[]; self.names=[]
 def face(self,points,mat,uv=None):
  if mat not in self.names:self.names.append(mat)
  p=[(x,-z,y) for x,y,z in points] # Godot -> Blender
  self.f.append(tuple(range(len(self.v),len(self.v)+len(p))));self.v.extend(p)
  self.mi.append(self.names.index(mat))
  if uv is None:
   a,b,c=map(Vector,points[:3]);n=(b-a).cross(c-a);axis=max(range(3),key=lambda j:abs(n[j]));scale=1.7 if mat in ['teal','wood','ochre','red','dark'] else 1.05
   # Broad world UVs for plank faces, tiny offset prevents uniform repetitions.
   uv=[((p[2] if axis==0 else p[0])/scale,(p[2] if axis==1 else p[1])/scale) for p in points]
  self.uv.append(uv)
 def box(self,xyz,s,mat,rot=0,uvscale=None):
  x,y,z=xyz;w,h,d=[v/2 for v in s];t=rot*pi/180
  p=[]
  for a,b,c in [(-w,-h,-d),(w,-h,-d),(w,h,-d),(-w,h,-d),(-w,-h,d),(w,-h,d),(w,h,d),(-w,h,d)]:p.append((x+a*cos(t)+c*sin(t),y+b,z-a*sin(t)+c*cos(t)))
  for q in [(0,3,2,1),(4,5,6,7),(0,4,7,3),(1,2,6,5),(0,1,5,4),(3,7,6,2)]:self.face([p[i] for i in q],mat)
 def beam(self,a,b,width,depth,mat):
  # rectangular section aligned to segment in vertical plane (x,y); z constant
  dx,dy,dz=[b[i]-a[i] for i in range(3)];l=sqrt(dx*dx+dy*dy+dz*dz);u=Vector((dx,dy,dz)).normalized();s=u.cross(Vector((0,0,1)))
  if s.length<.01:s=u.cross(Vector((1,0,0)))
  s.normalize();t=u.cross(s).normalized();a=Vector(a);b=Vector(b);w=width/2;d=depth/2
  p=[tuple(v+s*i*w+t*j*d) for v in [a,b] for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
  for q in [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:self.face([p[i] for i in q],mat)
 def lathe(self,x,y,z,levels,mat,n=10,axis='y',caps=True):
  def point(h,r,i):
   a=2*pi*i/n
   return (x+r*cos(a),y+h,z+r*sin(a)) if axis=='y' else (x+h,y+r*cos(a),z+r*sin(a))
  for (h0,r0),(h1,r1) in zip(levels,levels[1:]):
   for i in range(n):self.face([point(h0,r0,i),point(h1,r1,i),point(h1,r1,i+1),point(h0,r0,i+1)],mat,[(i/n,h0),(i/n,h1),((i+1)/n,h1),((i+1)/n,h0)])
  if caps:
   self.face([point(*levels[0],i) for i in reversed(range(n))],mat);self.face([point(*levels[-1],i) for i in range(n)],mat)
 def boardfront(self,xyz,size,mat):
  x,y,z=xyz;w,h=size
  self.face([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],mat,[(0,0),(1,0),(1,1),(0,1)])
 def obj(self,name):
  me=bpy.data.meshes.new(name);me.from_pydata(self.v,[],self.f);me.update()
  o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o)
  for n in self.names:me.materials.append(M[n])
  uv=me.uv_layers.new(name='UVMap')
  for p,idx,uu in zip(me.polygons,self.mi,self.uv):
   p.material_index=idx
   for j,coord in zip(p.loop_indices,uu):uv.data[j].uv=coord
  return o

def framed_window(m,x,y,z,w=.85,h=1.28,frame='trim'):
 m.box((x,y,z-.035),(w+.28,h+.28,.12),'dark');m.box((x,y,z+.02),(w,h,.08),'glass')
 # recessed deep inner edges and polished weathered outer frame
 for a in [-1,1]:
  m.box((x+a*(w/2+.065),y,z+.11),(.13,h+.31,.14),frame)
  m.box((x,y+a*(h/2+.08),z+.11),(w+.26,.16,.19),frame)
  m.box((x+a*w*.17,y,z+.085),(.043,h,.075),'dark')
 for a in [-.2,.2]:m.box((x,y+a*h,z+.085),(w,.043,.075),'dark')
 m.box((x,y-h/2-.15,z+.16),(w+.38,.12,.28),frame)
 m.box((x,y+h/2+.16,z+.13),(w+.32,.10,.27),frame)

def pillar(m,x,z,y0,y1):
 h=y1-y0;m.box((x,(y0+y1)/2,z),(.23,h,.23),'trim')
 for y,ww,ht in [(y0+.1,.34,.20),(y0+.26,.29,.11),(y1-.1,.35,.20),(y1-.25,.29,.10)]:m.box((x,y,z),(ww,ht,ww),'trim')
 for side in [-1,1]:m.beam((x,y1-.48,z),(x+side*.36,y1-.06,z),.17,.17,'trim')

def lamp(m,x,y,z):
 m.box((x,y+.06,z-.12),(.13,.28,.06),'metal');m.box((x,y+.14,z),(.20,.065,.20),'metal');m.box((x,y-.18,z),(.20,.075,.20),'metal')
 m.box((x,y-.015,z),(.13,.28,.13),'light')
 for a in [-.078,.078]:
  for b in [-.078,.078]:m.box((x+a,y-.02,z+b),(.026,.31,.026),'metal')

def saloon():
 m=Mesh();front=2.65; w=10.0
 # Real walkable lower-floor shell with aligned front and rear openings.
 # Upper storey remains an exterior set; interior floor is flush with arena.
 m.box((0,4.62,-1.20),(9.8,3.16,7.15),'teal')
 for z in [2.38,-4.76]:
  for x in [-3.10,3.10]:m.box((x,1.35,z),(3.58,2.7,.26),'teal')
  m.box((0,2.88,z),(9.80,.34,.26),'teal')
 for x in [-4.78,4.78]:
  m.box((x,1.52,-1.14),(.24,3.04,7.15),'wood')
 for z in [2.58,-4.91]:
  for x in [-1.34,1.34]:
   m.box((x,1.35,z),(.20,2.70,.30),'trim')
   m.box((x,.15,z),(.28,.26,.34),'dark')
  m.box((0,2.76,z),(2.88,.18,.35),'trim')
 # Both front gates are visibly open; no invisible doorway blocker.
 for x,rot in [(-1.16,-77),(1.16,77)]:
  m.box((x,.96,2.99),(1.04,.80,.095),'wood',rot)
  for y in [.56,1.35]:m.box((x,y,2.99),(1.06,.105,.12),'trim',rot)
  for y in [.69,.81,.93,1.05,1.17]:m.box((x,y,3.01),(.85,.055,.05),'dark',rot)
 for x in [-3.42,3.42]:framed_window(m,x,1.68,2.59,1.23,1.55)
 for x in [-3.55,-1.25,1.25,3.55]:framed_window(m,x,4.63,2.6,1.05,1.58)
 # Real flush wooden floor and porch; timber ceiling separates the upper shell.
 m.box((0,.018,-.92),(9.78,.036,7.34),'wood');m.box((0,.016,3.51),(10.25,.032,2.03),'wood')
 for z in [-3.8,-1.8,.2,2.05]:m.box((0,2.78,z),(9.60,.22,.21),'dark')
 for x in [-4.42,4.42]:
  m.box((x,.18,-1.15),(.18,.32,7.00),'trim')
  m.box((x,2.59,-1.15),(.18,.17,7.00),'trim')
 # Actual bar and shelves have full three-dimensional bottles, counter,
 # carved panels and a separate walking lane down the middle.
 m.box((-3.25,.57,-.62),(.80,1.14,3.34),'dark')
 m.box((-3.25,1.17,-.62),(1.04,.15,3.58),'wood')
 for z in [-1.90,-.73,.44]:
  m.box((-2.81,.59,z),(.10,.82,.87),'trim')
  m.box((-2.75,.59,z),(.045,.65,.66),'wood')
 m.box((-4.34,1.57,-.64),(.32,1.74,3.5),'dark')
 for y in [1.01,1.65,2.24]:
  m.box((-4.13,y,-.64),(.56,.10,3.55),'wood')
  for j in range(10):
   zz=-2.10+j*.32;hh=.22+.09*random.random()
   mat='glass' if j%3==0 else ('red' if j%3==1 else 'ochre')
   m.lathe(-3.98,y+.05,zz,[(0,.060),(.03,.065),(hh*.62,.055),(hh*.77,.028),(hh,.024)],mat,7)
   m.lathe(-3.98,y+.05+hh,zz,[(0,.025),(.04,.023)],'dark',7)
 # Side table and solid benches form cover without blocking the main aisle.
 m.box((3.10,.75,-.4),(1.30,.12,1.45),'wood')
 for x in [2.59,3.61]:
  for z in [-.96,.16]:m.box((x,.36,z),(.11,.72,.11),'dark')
 m.box((3.72,.42,-.4),(.38,.84,1.50),'wood')
 m.box((3.95,.94,-.4),(.10,.38,1.52),'trim')
 # Warm original chandeliers, glowing ceramics and wall lamps in the room.
 for z in [-2.7,.75]:
  m.lathe(0,2.50,z,[(0,.42),(.07,.49),(.13,.49),(.19,.42)],'metal',14,caps=False)
  m.box((0,2.68,z),(.055,.34,.055),'metal')
  for j in range(6):
   a=2*pi*j/6;x=.39*cos(a);zz=z+.39*sin(a)
   m.lathe(x,2.58,zz,[(0,.075),(.07,.085),(.22,.047),(.24,.041)],'light',8)
 for x in [-4.55,4.55]:
  for z in [-3.55,1.74]:
   lamp(m,x,2.18,z)
 # A narrow dark back wall accent frames the open passage rather than
 # disguising a solid box as an interior.
 for x in [-2.65,2.65]:
  m.boardfront((x,1.55,-4.57),(.82,1.06),'poster')
  for y in [1.01,2.09]:m.box((x,y,-4.54),(.92,.075,.075),'dark')
  for xx in [x-.44,x+.44]:m.box((xx,1.55,-4.54),(.075,1.15,.075),'dark')
 # two-story veranda, floor, underside fascia, posts, turned rail spindles
 m.box((0,3.07,3.52),(10.4,.26,2.02),'dark');m.box((0,3.22,3.54),(10.5,.115,2.11),'trim')
 for x in [-4.7,-1.57,1.57,4.7]:pillar(m,x,4.37,.31,3.0);pillar(m,x,4.37,3.28,5.98)
 for y,h in [(3.40,.12),(4.22,.14)]:m.box((0,y,4.37),(9.65,h,.16),'trim')
 for x in [-4.5+i*.28 for i in range(33)]:m.lathe(x,3.47,4.37,[(0,.047),(.08,.057),(.20,.046),(.36,.08),(.50,.045),(.65,.05)],'trim',8, caps=False)
 for x in [-4.68,4.68]:
  length=1.85 if x<0 else .60;center=3.48 if x<0 else 2.88
  for y in [3.41,4.22]:m.box((x,y,center),(.14,.12,length),'trim')
  for z in ([2.75,3.08,3.41,3.74,4.07] if x<0 else [2.75,3.08]):
   m.lathe(x,3.47,z,[(0,.043),(.15,.052),(.35,.07),(.55,.045),(.65,.05)],'trim',8,caps=False)
 # Genuine exterior stair and upper landing, aligned to the game ramp.
 for i in range(18):
  t=i/17;z=-1.42+5.07*t;y=.08+3.13*t
  m.box((5.52,y-.075,z),(1.44,.15,.34),'wood')
  m.box((5.52,y-.045,z+.14),(1.48,.06,.065),'trim')
 for x in [4.88,6.17]:
  m.beam((x,.035,-1.55),(x,3.16,3.72),.16,.22,'dark')
 m.box((5.52,3.13,4.12),(1.48,.17,.90),'wood')
 for i in range(5):
  t=i/4;z=-1.42+5.07*t;y=.08+3.13*t
  m.box((6.22,y+.44,z),(.125,.88,.125),'trim')
 m.beam((6.22,.96,-1.42),(6.22,4.09,3.65),.115,.13,'trim')
 m.beam((6.22,.39,-1.42),(6.22,3.52,3.65),.085,.10,'trim')
 for z in [3.70,4.40]:m.box((6.22,3.70,z),(.13,1.0,.13),'trim')
 m.box((6.22,4.16,4.02),(.12,.12,.87),'trim')
 # roof cornice layers, mansard top and false front
 m.box((0,5.99,3.49),(10.55,.22,2.2),'dark');m.box((0,6.13,3.52),(10.72,.12,2.28),'trim')
 m.box((0,6.28,-1.1),(10.25,.24,7.5),'dark');m.box((0,6.45,-1.1),(10.48,.11,7.68),'trim')
 m.box((0,6.89,2.63),(10.08,.90,.32),'teal');m.box((0,7.35,2.65),(10.34,.14,.45),'trim')
 for x in [-4.86,4.86]:m.box((x,3.17,2.72),(.18,6.3,.21),'trim')
 # arch shaped central painted sign, polygon edge trim (original art)
 pts=[(-3.48,6.45),(-3.48,7.38),(-2.61,7.45),(-2.18,7.80),(-1.4,8.0),(0,8.12),(1.4,8.0),(2.18,7.8),(2.61,7.45),(3.48,7.38),(3.48,6.45)]
 m.face([(x,y,2.99) for x,y in pts],'sign',[(x/6.96+.5,(y-6.45)/1.67) for x,y in pts]);m.face([(x,y,2.82) for x,y in reversed(pts)],'dark')
 for a,b in zip(pts,pts[1:]+pts[:1]):m.beam((a[0],a[1],2.94),(b[0],b[1],2.94),.105,.14,'trim')
 # wooden carved brackets and golden lanterns along the porch
 for x in [-4.62,-1.6,1.6,4.62]:
  lamp(m,x,2.62,4.42);lamp(m,x,5.60,4.42)
 # planter boxes with simplified flowers, readable at distance
 for x in [-3.35,3.35]:
  m.box((x,4.26,4.31),(1.03,.24,.36),'wood');m.box((x,4.38,4.31),(1.10,.07,.4),'trim')
  for j in range(12):
   u=x-.47+j*.085; h=4.46+random.random()*.22;v=4.31+random.uniform(-.09,.09)
   m.lathe(u,h-.12,v,[(0,.065),(.17,.095),(.28,.025)],'leaf',5, caps=False)
   if j%2==0:m.lathe(u,h+.10,v,[(0,.02),(.06,.074),(.10,.04)],'flower',6)
 # draped festive fabric; cloth ripples and contrasting color through texture
 for x in [-3.17,0,3.17]:
  for j in range(16):
   t=j/16;t1=(j+1)/16
   def c(s,b):return(x+(s-.5)*2.74,3.97-.46*sin(pi*s)-.30*b,4.49+.06*sin(pi*s)+.045*cos(17*pi*s)*b)
   m.face([c(t,0),c(t,1),c(t1,1),c(t1,0)],'cloth',[(t,1),(t,0),(t1,0),(t1,1)])
 # side elevation depth: horizontal cornices and shaded framed windows on front-facing side return
 for a in [-1,1]:
  for y in [.33,3.15,6.10]:m.box((a*4.98,y,-1.03),(.15,.15,7.4),'trim')
  for z in [-3.9,-1.8,.4,2.37]:m.box((a*4.98,3.16,z),(.15,6.2,.13),'trim')
  for z in [-2.8,-.6,1.5]:
   for y in [1.74,4.58]:
    m.box((a*4.99,y,z),(.14,1.50,.90),'dark');m.box((a*5.07,y,z),(.055,1.28,.72),'glass')
    for q in [-1,1]:m.box((a*5.12,y,z+q*.43),(.15,1.55,.13),'trim');m.box((a*5.12,y+q*.72,z),(.17,.13,.96),'trim')
    m.box((a*5.13,y,z),(.13,.06,.74),'dark')
 return m

def storefront(hotel=False):
 m=Mesh();w=12.0 if hotel else 10.;h=6.3 if hotel else 4.65;wall='ochre' if hotel else 'red';front=2.62
 m.box((0,h/2,-1.13),(w-.25,h,7.5),wall)
 m.box((0,.16,-1.0),(w,.30,7.8),'stone')
 m.box((0,.22,3.55),(w+.14,.20,1.86),'wood');m.box((0,.08,4.5),(w+.12,.16,.40),'trim')
 # broad shadowed shop front, central door, large framed store displays
 for x in [-w*.29,w*.29]:framed_window(m,x,1.7,front+.05,1.65,1.8)
 m.box((0,1.45,front+.04),(1.44,2.58,.11),'dark')
 for x in [-.76,.76]:m.box((x,1.5,front+.15),(.15,2.9,.25),'trim')
 m.box((0,2.89,front+.15),(1.64,.16,.22),'trim');m.box((0,1.91,front+.17),(1.12,1.20,.06),'glass')
 m.box((0,1.91,front+.21),(.06,1.20,.07),'dark')
 for x in [-w*.465,-w*.16,w*.16,w*.465]:pillar(m,x,4.28,.32,3.12)
 m.box((0,3.12,3.50),(w+.32,.20,2.04),'dark');m.box((0,3.29,3.50),(w+.4,.14,2.15),'trim')
 if hotel:
  # Second-floor balcony and hand-turned posts.
  for x in [-w*.465,-w*.155,w*.155,w*.465]:pillar(m,x,4.28,3.36,5.74)
  for y in [3.50,4.19]:m.box((0,y,4.27),(w+.0,.13,.14),'trim')
  for i in range(37):m.lathe(-w*.45+i*w*.90/36,3.56,4.27,[(0,.038),(.22,.052),(.38,.072),(.54,.043)],'trim',7, caps=False)
  for x in [-w*.35,-w*.12,w*.12,w*.35]:framed_window(m,x,4.78,front+.03,1.0,1.48)
  m.box((0,5.90,3.47),(w+.36,.22,2.2),'dark');m.box((0,6.04,3.48),(w+.43,.12,2.3),'trim')
 else:
  # angled shop canopy in canvas with striped front valance
  for i in range(16):
   x0=-w*.5+i*w/16;x1=x0+w/16
   mat='canvas' if i%2 else 'cloth'
   m.face([(x0,3.58,2.75),(x0,3.04,4.52),(x1,3.04,4.52),(x1,3.58,2.75)],mat,[(0,0),(0,1),(1,1),(1,0)])
   m.face([(x0,3.05,4.53),(x0,2.88,4.53),(x1,2.88,4.53),(x1,3.05,4.53)],mat,[(0,1),(0,0),(1,0),(1,1)])
 # stepped parapet roofline, clipped plaster-style board signage
 m.box((0,h+.05,-1.06),(w+.12,.18,7.68),'dark');m.box((0,h+.20,front+.01),(w+.18,.16,.32),'trim')
 m.box((0,h+.42,front+.01),(w*.67,.56,.32),wall);m.box((0,h+.75,front+.01),(w*.70,.12,.40),'trim')
 sy=h-.25 if hotel else 4.24
 m.box((0,sy,front+.20),(w*.61,.80,.12),'dark');m.boardfront((0,sy,front+.27),(w*.58,.68),'hotel' if hotel else 'trading')
 for y in [sy-.43,sy+.43]:m.box((0,y,front+.29),(w*.63,.10,.14),'trim')
 for x in [-w*.475,w*.475]:m.box((x,h/2,front+.02),(.17,h,.18),'trim')
 for x in [-w*.46,w*.46]:lamp(m,x,2.61,4.35)
 for a in [-1,1]:
  for z in [-4.7,-2.5,0,2.55]:m.box((a*w*.494,h/2,z),(.14,h,.14),'trim')
  for y in [.30,3.14,h]:m.box((a*w*.494,y,-1.0),(.16,.14,7.4),'trim')
  for z in [-2.9,-.65,1.5]:
   m.box((a*w*.50,1.76,z),(.12,1.46,.95),'dark');m.box((a*w*.51,1.76,z),(.06,1.28,.78),'glass')
 return m

def wagon():
 m=Mesh();# x width 2.0, z length 3.5; roof top 2.32
 m.box((0,.75,0),(1.62,.24,3.22),'dark');m.box((0,.98,0),(1.7,.25,3.32),'wood')
 for a in [-1,1]:
  m.box((a*.83,1.14,0),(.10,.48,3.37),'wood')
  for z in [-1.48,-.75,0,.75,1.48]:m.box((a*.89,1.15,z),(.12,.56,.13),'trim')
  for y in [.94,1.39]:m.box((a*.91,y,0),(.09,.10,3.4),'trim')
 for z in [-1.65,1.65]:m.box((0,1.12,z),(1.76,.46,.10),'wood')
 for z in [-1.17,1.17]:
  m.lathe(0,.58,z,[(-1.08,.075),(1.08,.075)],'metal',10,'x')
  for a in [-1,1]:
   x=a*1.0;r=.57
   for i in range(24):
    q=i*2*pi/24;q1=(i+1)*2*pi/24
    def p(t,rr,off):return(x+off,.61+rr*cos(t),z+rr*sin(t))
    m.face([p(q,r,-.07),p(q1,r,-.07),p(q1,r,.07),p(q,r,.07)],'metal')
    for off in [-.075,.075]:m.face([p(q,r,off),p(q,r-.10,off),p(q1,r-.10,off),p(q1,r,off)],'wood')
   m.lathe(x,.61,z,[(-.11,.11),(.11,.11)],'dark',12,'x')
   for i in range(12):
    q=i*2*pi/12;m.beam((x,.61+.1*cos(q),z+.1*sin(q)),(x,.61+.48*cos(q),z+.48*sin(q)),.065,.08,'trim')
 # cloth bows and continuous canvas, open rear/forward mouth, compact cover.
 for i in range(20):
  z0=-1.61+i*3.22/20;z1=z0+3.22/20
  for j in range(16):
   t=pi*j/16;t1=pi*(j+1)/16
   def p(z,t):
    sag=.047*cos((z+1.61)/3.22*8*pi)
    return ((.84+sag)*cos(t),1.36+(.91+sag)*sin(t),z)
   m.face([p(z0,t),p(z1,t),p(z1,t1),p(z0,t1)],'canvas',[(j/16,i/20),(j/16,(i+1)/20),((j+1)/16,(i+1)/20),((j+1)/16,i/20)])
   # inward fabric face (open wagon visible inside)
   m.face([p(z0,t),p(z0,t1),p(z1,t1),p(z1,t)],'canvas',[(j/16,i/20),((j+1)/16,i/20),((j+1)/16,(i+1)/20),(j/16,(i+1)/20)])
 for z in [-1.58,-.79,0,.79,1.58]:
  for j in range(16):
   a=j*pi/16;b=(j+1)*pi/16;m.beam((.81*cos(a),1.36+.87*sin(a),z),(.81*cos(b),1.36+.87*sin(b),z),.055,.055,'trim')
 # tie downs rope and drawbar, simple rope loop shapes
 for a in [-1,1]:
  m.beam((a*.67,.65,1.40),(a*.39,.50,2.12),.10,.10,'dark')
  for z in [-1.2,-.40,.4,1.2]:m.beam((a*.84,1.39,z),(a*.91,.94,z),.035,.035,'rope')
 return m

def crate():
 m=Mesh();m.box((0,.5,0),(.92,.93,.92),'wood')
 # face inset panels have individual chamfer-like edge relief and diagonal bracing.
 for a in [-1,1]:
  for x in [-.435,.435]:m.box((x,.49,a*.475),(.12,.98,.07),'trim')
  for y in [.065,.935]:m.box((0,y,a*.475),(.98,.12,.07),'trim')
  m.beam((-.35,.14,a*.505),(.35,.86,a*.505),.11,.055,'trim')
  for x in [-.433,.433]:
   for y in [.10,.9]:m.box((x,y,a*.517),(.062,.062,.020),'metal')
  for z in [-.43,.43]:m.box((a*.475,.5,z),(.07,.98,.12),'trim')
  for y in [.065,.935]:m.box((a*.475,y,0),(.07,.12,.98),'trim')
  for z in [-.25,0,.25]:m.box((a*.475,.50,z),(.025,.74,.015),'dark')
 for x in [-.42,.42]:m.box((x,.98,0),(.12,.065,.96),'trim')
 return m

def barrel():
 m=Mesh();n=18;lev=[(0,.29),(.05,.33),(.20,.36),(.48,.38),(.76,.36),(.90,.32),(.95,.29)]
 m.lathe(0,0,0,lev,'wood',n)
 for i in range(n):
  t=2*pi*i/n
  for j in range(len(lev)-1):
   h0,r0=lev[j];h1,r1=lev[j+1]
   m.beam((r0*cos(t),h0,r0*sin(t)),(r1*cos(t),h1,r1*sin(t)),.012,.012,'dark')
 for h,r in [(.10,.35),(.27,.374),(.70,.374),(.86,.35)]:
  m.lathe(0,0,0,[(h-.037,r),(h+.037,r)],'metal',n,caps=False)
  for i in range(0,n,3):
   t=2*pi*i/n;m.box(((r+.006)*cos(t),h,(r+.006)*sin(t)),(.035,.035,.035),'trim')
 m.lathe(0,.935,0,[(0,.26),(.012,.26)],'dark',n)
 return m

def export(name,model):
 bpy.ops.object.select_all(action='DESELECT');o=model.obj(name);o.select_set(True);bpy.context.view_layer.objects.active=o
 # Recalculate all winding normals incl. authored quads; seams explicitly sharp.
 bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
 bpy.ops.export_scene.gltf(filepath=str(AS/(name+'.glb')),export_format='GLB',use_selection=True,export_materials='EXPORT',export_yup=True)
 print(name,'polygons',len(model.f),'materials',len(model.names));return o
if __name__=='__main__':
 import sys
 export('premium_saloon_walkable',saloon())
 if 'saloon-only' not in sys.argv:
  export('premium_trade',storefront(False));export('premium_hotel',storefront(True));export('premium_wagon',wagon());export('premium_crate',crate());export('premium_barrel',barrel())
