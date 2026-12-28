"""餘燼號｜以 Blender 5.3 空白背景工作階段建立展示模型。"""
import bpy as b, math, random, os
from math import sin,cos,pi
from mathutils import Vector,Matrix
assert b.app.background and not b.data.filepath
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
sc.name='餘燼號｜實驗型探索艦'
base=os.path.dirname(os.path.abspath(__file__))
random.seed(41)
def group(name):
 global col
 col=b.data.collections.new(name)
 sc.collection.children.link(col)
def mat(name,color,metal=.7,rough=.42,wear=False,emit=0):
 m=b.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
 n=m.node_tree.nodes;link=m.node_tree.links.new;p=n.get('Principled BSDF')
 def setv(k,v):p.inputs[k].default_value=v
 setv('Base Color',(*color,1));setv('Metallic',metal);setv('Roughness',rough)
 if emit:
  setv('Emission Color',(*color,1));setv('Emission Strength',emit)
 if wear:
  tex=n.new('ShaderNodeTexCoord');tex.location=(-1000,150)
  noise=n.new('ShaderNodeTexNoise');noise.location=(-760,200)
  link(tex.outputs['Object'],noise.inputs['Vector'])
  noise.inputs['Scale'].default_value=4.8;noise.inputs['Detail'].default_value=8
  noise.inputs['Roughness'].default_value=.74
  ramp=n.new('ShaderNodeValToRGB');ramp.location=(-440,250)
  r=ramp.color_ramp;r.elements[0].position=.28;r.elements[0].color=(.035,.014,.008,1)
  r.elements[1].position=.71;r.elements[1].color=(*(c*1.28 for c in color),1)
  for t,k in [(.355,(.18,.061,.019)),(.39,tuple(c*.22 for c in color)),(.47,tuple(c*.77 for c in color))]:
   r.elements.new(t).color=(*k,1)
  link(noise.outputs[0],ramp.inputs[0]);link(ramp.outputs[0],p.inputs['Base Color'])
  fine=n.new('ShaderNodeTexNoise');fine.location=(-740,-160);fine.inputs['Scale'].default_value=90
  link(tex.outputs['Object'],fine.inputs['Vector'])
  bump=n.new('ShaderNodeBump');bump.location=(-300,-140);bump.inputs['Strength'].default_value=.32;bump.inputs['Distance'].default_value=.013
  link(fine.outputs[0],bump.inputs['Height']);link(bump.outputs[0],p.inputs['Normal'])
 return m
plate=mat('灰白陶金屬｜氧化',(.39,.368,.32),.63,.48,True)
steel=mat('鎳鋼｜磨損',(.24,.25,.26),.79,.38,True)
slate=mat('石墨隔熱板',(.095,.107,.119),.74,.46,True)
black=mat('碳纖維',(.018,.022,.028))
edge=mat('切削鋼',(.38,.39,.4),.87,.31)
rust=mat('燒蝕銅',(.35,.109,.034),.76,.4,True)
glass=mat('光學玻璃',(.009,.034,.05),.55,.13)
gold=mat('警示黃銅',(.74,.32,.042),.46,.46,True)
ink=mat('艦籍字樣',(.96,.79,.5),.2,.6,False,.22)
fire=mat('熾熱核心',(1,.135,.009),0,.29,False,7)
amber=mat('餘熱',(1,.079,.005),.2,.3,False,2.3)
def obj(name,data,loc,m):
 o=b.data.objects.new(name,data);col.objects.link(o);o.location=loc
 if m:data.materials.append(m)
 return o
def mesh(name,v,f,m,w=.018):
 data=b.data.meshes.new(name);data.from_pydata(v,[],f);data.update()
 o=obj(name,data,(0,0,0),m)
 if w:
  mod=o.modifiers.new('磨邊','BEVEL');mod.width=w;mod.segments=2;mod.harden_normals=True
  if w>=.02:
   data.materials.append(edge);mod.material=1
 return o
def box(loc,d,m=slate,w=.014,rot=0,name='裝甲模組'):
 x,y,z=[k/2 for k in d]
 v=[(a*x,c*y,h*z) for h in (-1,1) for a,c in [(-1,-1),(1,-1),(1,1),(-1,1)]]
 o=mesh(name,v,[(3,2,1,0),(4,5,6,7)]+[(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)],m,w)
 o.location=loc;o.rotation_euler.y=rot;return o
def beam(a,c,r,m=steel,t=None):
 a,c=Vector(a),Vector(c);v=c-a
 o=box((a+c)/2,(r,t or r,v.length),m,min(.023,r*.16),name='支撐桁架')
 o.rotation_euler=v.to_track_quat('Z','Y').to_euler();return o
X=(1,0,0);Y=(0,1,0);Z=(0,0,1)
def cyl(loc,r,h,m,axis=Y,n=16,inner=0,w=.009,phase=0):
 v=[];f=[]
 for rad in ([r,inner] if inner else [r]):
  for z in [-h/2,h/2]:
   for i in range(n):
    a=2*pi*i/n+phase;v.append((rad*cos(a),rad*sin(a),z))
 for i in range(n):
  j=(i+1)%n;f.append((i,j,j+n,i+n))
  if inner:f.extend([(2*n+j,2*n+i,3*n+i,3*n+j),(i+n,j+n,j+3*n,i+3*n),(j,i,i+2*n,j+2*n)])
 if not inner:f.extend([tuple(reversed(range(n))),tuple(range(n,2*n))])
 o=mesh('環形機件' if inner else '軸件',v,f,m,w);o.location=loc;o.rotation_euler=Vector(axis).to_track_quat('Z','Y').to_euler();return o
# 沿艦身剖面鋪設分離裝甲
shape=[(1,.28),(.56,1),(-.56,1),(-1,.28),(-1,-.34),(-.53,-1),(.53,-1),(1,-.34)]
def pt(sec,i,offset=0):
 x,y,z,w,h=sec;a,c=shape[i%8];return Vector((x,y+a*(w+offset),z+c*(h+offset)))
def panel(v,m,th=.065,w=.018):
 v=list(map(Vector,v));normal=(v[1]-v[0]).cross(v[2]-v[0]).normalized()
 k=len(v);vs=v+[a-normal*th for a in v]
 return mesh('分段外甲',vs,[tuple(range(k)),tuple(reversed(range(k,k*2)))]+[(i,i+k,(i+1)%k+k,(i+1)%k) for i in range(k)],m,w)
def hull(secs,paint=plate):
 v=[pt(s,i) for s in secs for i in range(8)];N=len(v)
 f=[tuple(reversed(range(8))),tuple(range(N-8,N))]
 for j in range(len(secs)-1):
  for i in range(8):
   a=j*8+i;c=j*8+(i+1)%8;f.append((a,c,c+8,a+8))
 mesh('壓力殼',v,f,black,.026)
 for j,(s,e) in enumerate(zip(secs,secs[1:])):
  for i in range(8):
   m=random.choice([paint,paint,steel]) if i in [0,1,2] else (slate if i in [3,7,5] else steel)
   a,c,d,g=pt(s,i,.09),pt(s,i+1,.09),pt(e,i+1,.09),pt(e,i,.09)
   def uv(u,t):return a.lerp(g,u).lerp(c.lerp(d,u),t)
   panel([uv(.015,.025),uv(.015,.975),uv(.985,.975),uv(.985,.025)],m,.085,.025)
   if i in (0,2,3,7) and min(s[3],e[3])>.58:
    normal=(c-a).cross(g-a).normalized()
    for u in (.09,.91):
     for t in (.13,.87):cyl(uv(u,t)+normal*.008,.026,.018,black,normal,6,w=0)
    if i in (3,7):
     panel([uv(u,t)+normal*.022 for u,t in [(.18,.23),(.18,.76),(.81,.76),(.81,.23)]],black,.022,.008)
     for u in [.26,.36,.46,.56,.66,.76]:
      beam(uv(u,.29)+normal*.03,uv(u,.7)+normal*.03,.029,steel)
group('01｜艦艏與導航艙')
hull([(1.19,0,0,1.41,1.18),(2.95,0,.015,1.36,1.12),(3.68,0,.025,1.22,.96),(4.38,0,0,1.07,.78),(5.48,0,-.08,.73,.49),(6.23,0,-.14,.25,.16)])
hull([(2.36,0,1.09,.58,.05),(3.21,0,1.06,.55,.27),(3.84,0,.88,.49,.2),(4.4,0,.72,.33,.04)],slate)
for s in (-1,1):
 for j in range(3):
  box((3.38+j*.3,s*(.544-j*.042),1.107-.102*j),(.272,.062,.22),glass,.022,.32)
 for i in range(7):box((1.48+i*.19,s*.38,1.285-i*.002),(.092,.56,.055),slate,.009)
 for i in range(3):cyl((5.53,s*(.42+i*.1),-.09),.052,.62-i*.13,edge,X)
 box((5.15,s*.946,.03),(.18,.05,.066),ink)
# 左舷識別字固定在斜甲
def mark(body,x,y,z,size):
 data=b.data.curves.new('艦籍','FONT');data.body=body;data.align_x='CENTER';data.align_y='CENTER';data.size=size;data.extrude=.004;data.offset=.004
 o=obj('識別字 '+body,data,(x,y,z),ink);o.rotation_euler=(.991,0,.026)
mark('EMBER',2.21,-1.198,.827,.382)
mark('EX - 01    /    SURVEY',2.21,-1.323,.633,.103)
group('02｜中央外露反應爐')
box((0,0,0),(3.4,1.62,1.68),black,.22)
cyl((0,0,0),1.08,2.16,rust,Y,12)
for s in (-1,1):
 for y,r,h,inn,m,n in [(1.06,1.18,.19,.96,slate,12),(1.17,1.05,.12,.87,edge,12),(1.2,.87,.21,0,black,32),(1.33,.83,.09,.74,rust,32),(1.34,.72,.07,.67,amber,32),(1.38,.55,.13,.42,steel,16),(1.44,.42,.07,0,fire,32),(1.5,.32,.1,.26,rust,12),(1.54,.17,.12,0,fire,12),(1.57,1.28,.17,1.15,slate,8),(1.67,1.22,.065,1.17,edge,8)]:
  cyl((0,s*y,0),r,h,m,Y,n,inn,.012,pi/n)
 for i in range(24):
  a=i*pi/12
  def radial(r,y):return (r*cos(a),s*y,r*sin(a))
  beam(radial(.535,1.395),radial(.935,1.35),.06,rust if i%3 else edge)
  cyl(radial(1.102,1.3),.047,.105,edge,Y,6)
  if i%3==0:
   beam(radial(.48,1.58),radial(1.22,1.6),.097,slate,.12)
   beam(radial(1.16,1.59),radial(1.26 if i in (6,18) else 1.53,1.47),.143,steel)
 cyl((0,s*1.63,0),.51,.12,slate,Y,8,.422)
 for z in (-1,1):
  for x in (-1,1):
   beam((x*.41,s*1.71,z*.17),(x*1.49,s*1.57,z*.76),.084,steel)
   beam((x*.53,s*1.59,z*1.11),(x*1.53,s*1.17,z*1.08),.145,steel)
for y in (-.56,-.32,0,.32,.56):
 cyl((0,y,1.092),.09,3.32,steel if y else rust,X)
for i in range(9):box((i*.285-1.14,0,1.19),(.233,1.43,.095),slate,.017)
group('03｜後部機體與維修通道')
hull([(-5.02,0,.04,.73,.62),(-4,0,.08,1.47,.98),(-2.8,0,.05,1.69,1.26),(-1.99,0,0,1.67,1.32),(-1.19,0,0,1.41,1.19)])
box((-2.48,0,1.42),(1.46,1.05,.185),steel,.045)
for x in (-2.94,-2.6,-2.26,-1.92):
 box((x,0,1.55),(.245,.76,.128),slate,.023)
for i in range(3):
 cyl((-2.56+i*.18,.12,1.67),.035,.69-i*.13,edge,Z)
box((-2.56,.12,1.97),(.25,.12,.095),slate)
for s in (-1,1):
 group('04｜左引擎' if s<0 else '05｜右引擎')
 y=s*1.54
 hull([(-5.53,y,.02,.72,.67),(-4.96,y,.04,.89,.85),(-4.16,y,.09,.995,.95),(-3.16,y,.085,1.04,1.01),(-2.16,y*.89,.05,.96,1.08),(-1.43,y*.73,.02,.53,.8)])
 for x,r,h,inn,m in [(-5.55,.802,.2,.64,steel),(-5.78,.745,.38,.59,black),(-6.01,.68,.22,.56,steel),(-6.18,.633,.17,.55,slate),(-5.73,.58,.06,0,black),(-5.87,.512,.08,.458,amber),(-5.91,.36,.25,.29,steel),(-5.98,.26,.085,0,amber)]:
  cyl((x,y,.02),r,h,m,X,16,inn,.017,pi/16)
 for i in range(16):
  a=i*pi/8
  beam((-5.6,y+.78*cos(a),.02+.78*sin(a)),(-6.24,y+.66*cos(a),.02+.66*sin(a)),.068,slate)
 for i in range(3):
  cyl((-3.46,y+s*(.37+.119*i),.975-.079*i),.05,1.3,rust if i==1 else edge,X)
 for x in (-3.95,-3.52,-3.08):
  box((x,y,1.102),(.354,.63,.073),slate,.021)
  for k in range(4):box((x-.111+.074*k,y,1.15),(.026,.52,.04),edge,.005)
 for x in (-4.84,-4.68):
  beam((x,y+s*.938,.309),(x,y+s*.546,.966),.068,gold)
 for x in (-3.1,3.18):
  y0=2.14 if x<0 else 1.14
  y1=3.57 if x<0 else 2.48
  def foil(u,v):
   return Vector((x+u*(1.34-.59*v)-.77*v,s*(y0+(y1-y0)*v),-.36-.57*v-.045*u))
  for j in range(3):
   low=j/3+.008;high=(j+1)/3-.008
   vertices=[foil(low,0),foil(high,0),foil(high,1),foil(low,1)]
   panel(vertices if s>0 else vertices[::-1],plate if j!=1 else steel,.126,.022)
  beam(foil(0,1),foil(1,1),.089,slate)
  beam(foil(0,.89),foil(1,.89),.049,gold)
  beam(foil(0,0),foil(1,0),.22,slate)
 for i in range(3):
  x=-3.97+.32*i
  box((x,s*2.57,.47),(.27,.048,.121),black,.012,.015)
  for k in range(3):box((x-.08+k*.08,s*2.604,.475),(.041,.054,.084),steel,.004,.22)
 for x in (-4.08,-3.16):
  beam((x,s*2.58,.36),(x,s*2.13,1.04),.039,slate)
 for i in range(2):
  beam((-4.66,s*2.537,-.23+i*.081),(-2.92,s*2.68,-.23+i*.081),.041,rust if i else edge)
 for x in (-4.49,-4.2,-3.17,-3.02):
  box((x,s*(2.637+(x+3.35)*.08),-.19),(.071,.127,.217),slate,.015)
 for side in (-1,1):
  beam((side*.43,s*1.69,0),(side*1.41,s*1.62,0),.144,steel)
  beam((side*.51,s*1.773,0),(side*1.19,s*1.71,0),.05,black)
  for z in (-1,1):
   beam((side*.98,s*1.58,z*.85),(side*1.48,s*1.22,z*.94),.16,slate)
   cyl((side*1.02,s*1.71,z*.84),.063,.08,edge,Y,6)
 for k in range(4):
  box((2.69+k*.05,s*1.464,.415),(.023,.036,.139),gold,.003,.25)
group('06｜停泊支架')
for s in (-1,1):
 for x,y in [(-3.31,1.54),(2.36,.73)]:
  y*=s
  box((x,y,-1.054),(1.03,.57,.29),slate,.062)
  for j in (-1,1):
   beam((x+.37*j,y,-1.14),(x+.14*j,y*1.24,-1.84),.147,steel)
   beam((x+.32*j,y+s*.16,-1.18),(x+.08*j,y*1.24+s*.16,-1.78),.079,edge)
  cyl((x,y*1.24,-1.781),.18,.535,slate)
  box((x,y*1.24,-1.958),(.96,.59,.172),steel,.05)
  box((x,y*1.24,-2.065),(1.02,.63,.087),black,.024)
group('07｜展示棚與燈光')
def light(loc,power,size,color,target=(0,0,0),kind='AREA'):
 data=b.data.lights.new('工作燈',kind);data.energy=power;data.color=color
 if kind=='AREA':data.shape='DISK';data.size=size
 else:data.shadow_soft_size=size
 o=obj('工作燈',data,loc,None);o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
light((-3,-4,8),1450,6,(1,.898,.77))
light((3,4,5),2150,5,(.68,.8,1))
light((-8,3,2),990,4,(.96,.69,.43))
light((6,-6,2),620,5,(.87,.9,1))
for s in (-1,1):light((0,s*1.95,0),36,.42,(1,.125,.012),kind='POINT')
floor=mat('機庫地坪',(.072,.084,.096),.38,.54,True)
box((0,0,-2.23),(1200,1200,.23),floor,0)
for s in (-1,1):
 for j in range(-6,7):box((j*1.2,s*3.05,-2.112),(1.045,.045,.004),gold,0)
cam=obj('餘燼號｜展示鏡頭',b.data.cameras.new('展示鏡頭'),(-11.1,-23,4.9),None)
cam.rotation_euler=(Vector((-.42,0,-.14))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.lens=65;sc.camera=cam
sc.world=b.data.worlds.new('機庫');sc.world.color=(.19,.215,.255)
sc.render.engine='CYCLES';sc.view_settings.exposure=-.64;sc.cycles.samples=28;sc.cycles.max_bounces=4;sc.cycles.use_denoising=True
sc.render.resolution_x=1280;sc.render.resolution_y=720;sc.render.resolution_percentage=100
sc.view_settings.look='AgX - Medium High Contrast'
sc.render.filepath='//ember_ex01.png'
b.context.view_layer.update()
for area in b.context.screen.areas:
 if area.type=='VIEW_3D':
  space=area.spaces.active;space.overlay.show_overlays=False
  space.shading.color_type='MATERIAL';space.shading.show_cavity=True
  region=space.region_3d;region.view_distance=16;region.view_rotation=cam.rotation_euler.to_quaternion()
print('OBJECTS',len(sc.objects))
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=os.path.join(base,'ember_ex01.blend'))
b.ops.render.render(write_still=True)

