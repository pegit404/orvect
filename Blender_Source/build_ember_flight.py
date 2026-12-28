"""餘燼號｜以 Blender 5.3 空白背景工作階段建立展示模型。"""
import bpy as b, math, random, os
from math import sin,cos,pi
from mathutils import Vector,Matrix
assert b.app.background and not b.data.filepath
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
sc.name='餘燼號｜實驗型探索艦｜飛行'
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
  noise.inputs['Scale'].default_value=3.3;noise.inputs['Detail'].default_value=8
  noise.inputs['Roughness'].default_value=.74
  ramp=n.new('ShaderNodeValToRGB');ramp.location=(-440,250)
  r=ramp.color_ramp;r.elements[0].position=.28;r.elements[0].color=(.035,.014,.008,1)
  r.elements[1].position=.71;r.elements[1].color=(*(c*1.28 for c in color),1)
  for t,k in [(.355,(.138,.055,.019)),(.39,tuple(c*.22 for c in color)),(.47,tuple(c*.77 for c in color))]:
   r.elements.new(t).color=(*k,1)
  link(noise.outputs[0],ramp.inputs[0]);link(ramp.outputs[0],p.inputs['Base Color'])
  fine=n.new('ShaderNodeTexNoise');fine.location=(-740,-160);fine.inputs['Scale'].default_value=90
  link(tex.outputs['Object'],fine.inputs['Vector'])
  bump=n.new('ShaderNodeBump');bump.location=(-300,-140);bump.inputs['Strength'].default_value=.32;bump.inputs['Distance'].default_value=.013
  link(fine.outputs[0],bump.inputs['Height']);link(bump.outputs[0],p.inputs['Normal'])
 return m
plate=mat('灰白陶金屬｜氧化',(.202,.19,.17),.79,.415,True)
steel=mat('鎳鋼｜磨損',(.163,.17,.18),.79,.38,True)
slate=mat('石墨隔熱板',(.095,.107,.119),.74,.46,True)
black=mat('碳纖維',(.018,.022,.028))
edge=mat('切削鋼',(.38,.39,.4),.87,.31)
rust=mat('燒蝕銅',(.35,.109,.034),.76,.4,True)
glass=mat('光學玻璃',(.006,.019,.031),.36,.32)
gold=mat('警示黃銅',(.74,.32,.042),.46,.46,True)
ink=mat('艦籍字樣',(.85,.747,.56),.2,.6,False,.22)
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

# 後掠翼的裝甲依分段剖面鋪設
def deck(y):return .666-.121*abs(y)
def slab(points,m,depth=.09,w=.019):
 v=[Vector(p) for p in points]
 if sum(p.x*q.y-p.y*q.x for p,q in zip(v,v[1:]+v[:1]))<0:v.reverse()
 panel(v,m,depth,w)
def tile(points,s,m=plate,off=0,th=.085,w=.017):
 slab([(x,s*y,deck(y)+off) for x,y in points],m,th,w)
def inset(points,d):
 center=sum((Vector(p) for p in points),Vector((0,0)))/len(points)
 return [Vector(p).lerp(center,d) for p in points]
def bolt(x,y,z,r=.028):
 cyl((x,y,z),r,.015,black,Z,8,w=.002)
 cyl((x,y,z+.009),r*.61,.011,edge,Z,6,w=.002)
def hatch(x,y,dx,dy,s,m):
 a=dx*.5;c=dy*.5;t=min(a,c)*.32
 pts=[(x+i,y+j) for i,j in [(-a,-c+t),(-a+t,-c),(a-t,-c),(a,-c+t),(a,c-t),(a-t,c),(-a+t,c),(-a,c-t)]]
 tile(pts,s,black,.032,.043,.008);tile(inset(pts,.055),s,m,.064,.038,.012)
 for i in (-1,1):
  for j in (-1,1):
   yy=y+c*.72*j;bolt(x+a*.78*i,s*yy,deck(yy)+.067,.021)
def edgegear(a,c):
 a,c=Vector(a),Vector(c)
 beam(a,c,.105,steel)
 for t in (.15,.5,.83):
  p=a.lerp(c,t)
  beam(p-Vector((0,0,.22)),p+Vector((0,0,.24)),.079,slate)
group('01｜中央龍骨與駕駛艙')
hull([(-6.71,0,-.062,.49,.24),(-5.99,0,.028,.75,.43),(-4.75,0,.09,.86,.59),(-3.26,0,.11,.84,.63),(-1.68,0,.12,.82,.62),(-.37,0,.12,.9,.66),(1.19,0,.1,.89,.68),(2.61,0,.08,.78,.6),(3.52,0,0,.69,.51),(4.69,0,-.067,.52,.32)],steel)
# 駕駛艙的深色分割玻璃與框架
for s in (-1,1):
 for x0,x1,w0,w1,z0,z1 in [(-6.84,-6.14,.49,.7,.21,.65),(-6.14,-5.33,.7,.71,.65,.75)]:
  pts=[(x0,0,z0+.05),(x0,s*w0,z0),(x1,s*w1,z1),(x1,0,z1+.05)]
  slab(pts,glass,.23,.018)
  for a,c in zip(pts,pts[1:]+pts[:1]):beam(a,c,.045,edge)
  panel([(x0,s*w0,z0),(x0,s*(w0+.1),.04),(x1,s*(w1+.13),.04),(x1,s*w1,z1)],glass,.025,.01)
  beam((x0,s*w0,z0),(x0,s*(w0+.1),.04),.059,steel)
  beam((x0,s*(w0+.1),.04),(x1,s*(w1+.13),.04),.062,edge)
 for i in range(5):
  box((-4.84+i*.24,s*.615,.707+i*.009),(.162,.138,.056),slate,.012)
for x in (-4.69,-3.57,-2.45,-1.33):
 box((x,0,.825), (1.079,.814,.088),steel,.024)
 for i in (-1,1):
  for j in (-1,1):bolt(x+i*.43,j*.32,.875)
for y in (-.28,.28):
 beam((-4.4,y,.88),(-.31,y,.89),.036,edge)
group('02｜主翼裝甲與艦籍')
# 左右兩片主翼的前緣、根部及後掠切角
for s in (-1,1):
 stations=[(-6.27,.56,1.86),(-5.8,.7,2.05),(-4.65,.72,2.42),(-3.83,.72,2.68),(-2.52,.72,3.04),(-1.04,.72,3.39),(.32,.72,3.75),(1.55,.72,4.48),(2.23,.72,4.58),(2.95,.72,4.6)]
 for j,((x,y,w),(xx,yy,ww)) in enumerate(zip(stations,stations[1:])):
  def xy(u,t):
   a=y+(yy-y)*u;d=w+(ww-w)*u
   return x+(xx-x)*u,a+(d-a)*t
  pts=[xy(0,0),xy(1,0),xy(1,1),xy(0,1)]
  tile(pts,s,black,-.071,.707,.02)
  tile(pts,s,slate,-.73,.095)
  cuts=[0,.21,.81,1] if j<6 else [0,.42,.82,1]
  for k,(lo,hi) in enumerate(zip(cuts,cuts[1:])):
   ps=[xy(0,lo),xy(1,lo),xy(1,hi),xy(0,hi)]
   tile(inset(ps,.024),s,plate if k==1 or j%3 else steel)
   if k!=1 or j not in [3,4]:
    for u,t in inset(ps,.186)[::2]:
     bolt(u,s*t,deck(t)+.003,.024)
  a=(x,s*w,deck(w)-.421);c=(xx,s*ww,deck(ww)-.421)
  edgegear(a,c)
  for f in (.14,.32,.5,.68,.86):
   q=Vector(a).lerp(Vector(c),f)
   box(q,(.064,.137,.43),slate,.009,.23)
  if j in (1,2,4,6):
   i=(x+xx)/2
   box((i,s*((w+ww)*.5+.045),deck(w)-.37),(.45,.115,.284),black,.018)
   box((i,s*((w+ww)*.5+.115),deck(w)-.37),(.32,.035,.164),steel,.012)
 # 艦名銘板
 p=[(-3.95,1.42),(-3.74,1.15),(-1.38,1.15),(-1.13,1.45),(-1.57,2.71),(-3.74,2.24)]
 tile(p,s,black,.037,.048);tile(inset(p,.021),s,steel,.07,.051)
 for u,t in inset(p,.109):bolt(u,s*t,deck(t)+.08)
 hatch(-5.22,1.46,.74,.48,s,steel)
 hatch(-4.25,1.79,.47,.32,s,plate)
 hatch(-.85,2.03,.46,.54,s,steel)
 hatch(.48,2.74,.58,.98,s,plate)
 hatch(1.78,3.51,.9,.81,s,steel)
 for j in range(3):
  hatch(-3.7+j*1.35,2.53+j*.35,.5,.17,s,steel)
 # 進氣口與導流瓣
 box((1.63,s*1.488,.528),(1.37,1.17,.197),black,.046)
 for k in range(11):
  box((1.038+k*.119,s*1.48,.649),(.035,1.012,.056),edge,.006,.31)
 for y in (.95,2.02):
  beam((.93,s*y,.624),(2.36,s*y,.648),.116,steel)
  beam((.81,s*y,.602),(1.46,s*y,.941),.099,edge)
  beam((1.46,s*y,.941),(1.58,s*y,.644),.133,slate)
 for y in (2.18,4.18):
  box((2.561,s*y,deck(y)+.066),(.76,.24,.15),steel,.027)
  for x in (2.34,2.78):bolt(x,s*y,deck(y)+.148,.042)
 cyl((2.235,s*4.636,-.286),.373,.145,slate,Y,24)
 cyl((2.235,s*4.719,-.286),.318,.068,edge,Y,24,.279)
 for k in range(10):
  a=k*pi/5;cyl((2.235+.247*cos(a),s*4.74,-.286+.247*sin(a)),.023,.052,black,Y,6)
 # 引擎外側延伸的輔翼
 pts=[(2.81,2.62),(4.08,2.81),(5.38,3.18),(5.28,3.64),(3.42,4.48),(2.81,4.48)]
 tile(pts,s,black,-.141,.65)
 tile(pts,s,steel,-.74,.08)
 tile(pts,s,plate,-.079,.082)
 tile(inset(pts,.164),s,steel,-.048,.04)
 for a,c in zip(pts[2:],pts[3:]):
  edgegear((a[0],s*a[1],deck(a[1])-.441),(c[0],s*c[1],deck(c[1])-.441))
 for i in range(4):
  box((3.57+i*.399,s*(4.436-i*.176),-.28),(.27,.157,.23),slate,.021).rotation_euler.z=-s*.42
 for i in range(2):
  beam((2.87,s*(3.32+i*.1),.247),(3.77,s*(3.32+i*.1),.244),.061,edge)
# 中文標記轉成網格以供其他電腦使用
cn=b.data.fonts.load('C:/Windows/Fonts/msjhbd.ttc')
def mark(text,s,y,size,font=None):
 d=b.data.curves.new('艦籍','FONT');d.body=text;d.align_x='CENTER';d.align_y='CENTER';d.size=size;d.extrude=.002
 if font:d.font=font
 else:d.offset=.007
 o=obj('艦籍 '+text,d,(-2.53,s*y,deck(y)+.087),ink)
 o.rotation_euler=(math.atan(.121),0,pi if s>0 else 0)
 b.context.view_layer.update()
 me=b.data.meshes.new_from_object(o.evaluated_get(b.context.evaluated_depsgraph_get()))
 new=b.data.objects.new(o.name+'｜銘板',me);col.objects.link(new);new.matrix_world=o.matrix_world.copy()
 b.data.objects.remove(o,do_unlink=True);b.data.curves.remove(d)
for s in (-1,1):
 mark('EMBER',s,1.617,.519)
 mark('餘燼號',s,2.071,.392,cn)
b.data.fonts.remove(cn)
group('03｜背部維修蓋與天線')
for r,z,h,m in [(.689,.89,.114,black),(.63,.948,.096,steel),(.56,1.01,.056,edge),(.514,1.046,.044,slate),(.462,1.077,.033,steel)]:
 cyl((.397,0,z),r,h,m,Z,48)
for k in range(12):
 a=k*pi/6;bolt(.397+.544*cos(a),.544*sin(a),1.05,.025)
box((.415,0,1.105),(.088,.894,.038),slate,.009)
box((.688,0,1.116),(.37,.17,.044),steel,.008)
for r,z,h in [(.152,.935,.14),(.107,1.063,.18),(.057,1.262,.29),(.018,1.774,1)]:
 cyl((1.424,.53,z),r,h,slate,Z)
for s in (-1,1):
 for j in range(3):
  y=s*(.174+j*.172)
  for a,c in [((1.25,y,.837),(2.39,y,.806)),((2.39,y,.806),(2.78,y,.566)),((2.78,y,.566),(4.28,y,.402))]:
   beam(a,c,.106,slate if j!=1 else edge)
  for x in (1.82,1.96,2.1,2.24):
   cyl((x,y,.825),.089,.054,steel,X)
 beam((1.22,s*.78,.844),(4.76,s*.676,.364),.204,steel)
group('04｜雙聯主推進器')
for s in (-1,1):
 y=s*2.016;z=-.14
 def ring(x,r,h,m,ir=0,n=32):
  return cyl((x,y,z),r,h,m,X,n,ir,.014)
 ring(3.72,.859,2.63,black)
 for x,r,h,m in [(2.94,.983,.21,slate),(3.083,.921,.081,edge),(3.841,.888,1.381,steel),(4.41,.96,.21,slate),(4.558,.915,.066,edge),(5.196,.662,1.226,black),(5.78,.84,.227,steel),(5.907,.894,.088,edge),(6.101,.909,.298,slate)]:
  ring(x,r,h,m)
 for j in range(12):
  a=j*pi/6
  def polar(x,r,angle=a):return (x,y+r*cos(angle),z+r*sin(angle))
  axis=(0,cos(a),sin(a))
  o=box(polar(3.716,.886),(1.063,.403,.059),plate if j%4==0 else steel,.022);o.rotation_euler.x=a-pi/2
  for x in (3.295,4.144):cyl(polar(x,.927),.033,.032,slate,axis,8)
  r=.784 if j%2==0 else .731
  cyl(polar(5.04,r),.087,1.043,edge,X)
  for x,rad,h in [(4.652,.151,.16),(4.928,.117,.286),(5.305,.125,.09),(5.487,.154,.135)]:
   cyl(polar(x,r),rad,h,slate if x!=4.928 else steel,X)
  beam(polar(5.487,r),polar(5.815,.618),.144,slate)
 for i in range(6):ring(5.446+i*.048,.748,.026,steel)
 for j in range(24):
  a=j*pi/12
  o=box(polar(5.728,.838),(.393,.137,.094),slate,.012);o.rotation_euler.x=a-pi/2
  pts=[polar(6.12,.926,a-.127),polar(6.12,.926,a+.127),polar(6.837,.814,a+.118),polar(6.837,.814,a-.118)]
  panel(pts,steel if j%3 else slate,.075,.014)
  cyl(polar(6.308,.917),.029,.029,black,(0,cos(a),sin(a)),6)
 ring(6.255,.974,.092,steel,.842)
 ring(6.438,.794,.436,rust,.704)
 ring(6.611,.733,.091,fire)
 ring(6.693,.723,.057,amber,.649)
 ring(6.732,.548,.069,fire)
# 尾焰以多層透明發光表面構成，沿噴射方向逐漸消散
group('05｜離子尾焰與火星')
def shader(name):
 m=b.data.materials.new(name);m.use_nodes=True;m.node_tree.nodes.clear()
 return m
def graph(tree):
 global node,connect,calc
 def node(kind,*xy):
  n=tree.nodes.new('ShaderNode'+kind);n.location=xy or (0,0);return n
 def connect(a,c):tree.links.new(a,c)
 def calc(op,a,c):
  n=node('Math');n.operation=op
  for i,k in enumerate([a,c]):
   if isinstance(k,(int,float)):n.inputs[i].default_value=k
   else:connect(k,n.inputs[i])
  return n.outputs[0]
def jet(name,color,power):
 m=shader(name);graph(m.node_tree)
 tex=node('TexCoord');sep=node('SeparateXYZ');connect(tex.outputs['Generated'],sep.inputs[0])
 mapping=node('VectorMath');mapping.operation='MULTIPLY';mapping.inputs[1].default_value=(1.7,7,7);connect(tex.outputs['Generated'],mapping.inputs[0])
 noise=node('TexNoise');noise.inputs['Scale'].default_value=2.1;connect(mapping.outputs[0],noise.inputs[0])
 em=node('Emission');em.inputs[0].default_value=(*color,1)
 strength=calc('MULTIPLY',calc('POWER',calc('SUBTRACT',1,sep.outputs[0]),2.65),calc('POWER',noise.outputs[0],3.4))
 connect(calc('MULTIPLY',strength,power),em.inputs[1])
 add=node('AddShader');connect(node('BsdfTransparent').outputs[0],add.inputs[0]);connect(em.outputs[0],add.inputs[1]);connect(add.outputs[0],node('OutputMaterial').inputs[0])
 return m
hot=jet('白熾焰心',(1,.54,.188),58)
flare=jet('橙色外焰',(1,.194,.027),11)
halo=jet('熱霧',(1,.117,.01),.69)
for s in (-1,1):
 for length,r,m in [(2.01,.45,hot),(3.17,.591,flare),(4.18,.69,halo)]:
  v=[];f=[]
  for i in range(19):
   t=i/18
   for j in range(36):
    a=j*pi/18;rad=r*(1-.87*t)*random.uniform(.93,1.07)
    if m==halo:rad*=1+1.92*t
    v.append((6.666+t*length,s*2.016+rad*cos(a),-.14+rad*sin(a)))
    if i:
     k=i*36+j;l=i*36+(j+1)%36
     f.append((k-36,l-36,l,k))
  o=mesh('推進尾焰',v,f,m,0);o.visible_shadow=False;o.visible_diffuse=False
 for k in range(51):
  a=random.random()*2*pi;t=random.random()**1.6*2.81;r=random.uniform(.32,.86)*(1+t*.156)
  p=Vector((6.81+t,s*2.016+r*cos(a),-.14+r*sin(a)))
  beam(p,p+Vector((random.uniform(.02,.147),.016*cos(a),.016*sin(a))),random.uniform(.003,.012),fire)
group('06｜星空與攝影棚')
def light(loc,power,size,color,target=(0,0,0),kind='AREA'):
 data=b.data.lights.new('工作燈',kind);data.energy=power;data.color=color
 if kind=='AREA':data.shape='DISK';data.size=size
 else:data.shadow_soft_size=size
 o=obj('工作燈',data,loc,None);o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler()

light((-4,-4,9),1120,6,(1,.874,.746))
light((0,6,6),930,5,(.739,.84,1))
light((-9,-1,6),500,4,(1,.91,.78))
light((6,-5,4),584,4,(.85,.89,1))
for s in (-1,1):light((7.18,s*2.016,-.14),118,.55,(1,.259,.043),kind='POINT')
cam=obj('餘燼號｜飛行鏡頭',b.data.cameras.new('飛行鏡頭'),(13.3,-21.7,15.8),None)
cam.rotation_euler=(Vector((.389,0,0))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.lens=57;cam.data.shift_x=.043;cam.data.shift_y=-.046;sc.camera=cam
world=b.data.worlds.new('星際塵埃');sc.world=world;world.use_nodes=True
tree=world.node_tree;tree.nodes.clear();graph(tree)
normal=node('TexCoord').outputs['Normal']
space=node('TexNoise');connect(normal,space.inputs[0]);space.inputs['Scale'].default_value=6.8;space.inputs['Detail'].default_value=9;space.inputs['Roughness'].default_value=.721
ramp=node('ValToRGB');connect(space.outputs[0],ramp.inputs[0])
r=ramp.color_ramp;r.elements[0].position=.29;r.elements[0].color=(.002,.004,.009,1);r.elements[1].position=.765;r.elements[1].color=(.136,.069,.034,1)
r.elements.new(.562).color=(.011,.025,.044,1)
r.elements.new(.647).color=(.035,.029,.039,1)
sky=ramp.outputs[0]
for scale,threshold,power in [(107,.042,4),(289,.056,1.5)]:
 stars=node('TexVoronoi');connect(normal,stars.inputs[0]);stars.inputs['Scale'].default_value=scale
 bright=calc('MULTIPLY',calc('MAXIMUM',calc('SUBTRACT',1,calc('DIVIDE',stars.outputs[0],threshold)),0),power)
 add=node('VectorMath');add.operation='ADD';connect(sky,add.inputs[0]);connect(bright,add.inputs[1]);sky=add.outputs[0]
bg=node('Background');connect(sky,bg.inputs[0]);connect(bg.outputs[0],node('OutputWorld').inputs[0])
# 高亮尾焰光暈
nt=b.data.node_groups.new('光暈','CompositorNodeTree');sc.compositing_node_group=nt
nt.interface.new_socket(name='Image',in_out='OUTPUT',socket_type='NodeSocketColor')
src=nt.nodes.new('CompositorNodeRLayers');gl=nt.nodes.new('CompositorNodeGlare');gl.inputs['Type'].default_value='Fog Glow';gl.inputs['Quality'].default_value='High'
dst=nt.nodes.new('NodeGroupOutput');nt.links.new(src.outputs['Image'],gl.inputs[0]);nt.links.new(gl.outputs[0],dst.inputs[0])
sc.render.engine='CYCLES';sc.view_settings.exposure=-.22;sc.cycles.samples=24;sc.cycles.max_bounces=4;sc.cycles.transparent_max_bounces=16;sc.cycles.use_denoising=True
sc.render.resolution_x=1920;sc.render.resolution_y=1080;sc.render.resolution_percentage=100
sc.view_settings.look='AgX - Medium High Contrast'
sc.render.filepath='//ember_flight.png'
b.context.view_layer.update()
for area in b.context.screen.areas:
 if area.type=='VIEW_3D':
  space=area.spaces.active;space.overlay.show_overlays=False
  space.shading.color_type='MATERIAL';space.shading.show_cavity=True
  region=space.region_3d;region.view_distance=20;region.view_rotation=cam.rotation_euler.to_quaternion()
print('OBJECTS',len(sc.objects))
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=os.path.join(base,'ember_flight.blend'))
b.ops.render.render(write_still=True)

