"""場 04 檢修窗與直線維修臂。暫定外觀。僅供 Blender 背景模式建置。"""
import bpy as b
from math import sin,cos,pi
from pathlib import Path
from mathutils import Vector
assert b.app.background and not b.data.filepath
b.ops.wm.read_factory_settings(use_empty=True)
root=Path(__file__).parent
sc=b.context.scene
def metal(name,color,m=.68,r=.35,emit=0):
 a=b.data.materials.new(name);a.use_nodes=True;a.diffuse_color=(*color,1)
 p=a.node_tree.nodes.get('Principled BSDF')
 for key,val in [('Base Color',(*color,1)),('Metallic',m),('Roughness',r),('Emission Color',(*color,1)),('Emission Strength',emit)]:p.inputs[key].default_value=val
 return a
gun=metal('Graphite alloy',(.067,.079,.095))
nickel=metal('Nickel',(.43,.43,.41))
dark=metal('Ceramic',(.011,.017,.021),.24)
bronze=metal('Copper',(.55,.218,.066))
yellow=metal('Ochre',(.79,.345,.032),.4)
white=metal('Etching',(.94,.85,.66),.1,.38,.33)
red=metal('Limit',(.79,.041,.01),.32,.33,.5)
green=metal('Stable',(.09,.62,.52),.26,.29,.32)
lit=metal('Auxiliary', (1,.39,.05),.15,.3,4)
def finish(m,w):
 o=b.context.object;o.data.materials.append(m)
 if w:
  v=o.modifiers.new('磨邊','BEVEL');v.width=w;v.segments=2;v.harden_normals=True
 return o
def box(x,y,z,a,c,h,m,w=.009,rot=0):
 b.ops.mesh.primitive_cube_add(size=1,location=(x,y,z),rotation=(0,0,rot))
 for v in b.context.object.data.vertices:v.co=Vector((v.co.x*a,v.co.y*c,v.co.z*h))
 return finish(m,w)
def disc(x,y,z,r,h,m,n=48):
 b.ops.mesh.primitive_cylinder_add(vertices=n,radius=r,depth=h,location=(x,y,z))
 return finish(m,min(.007,h*.2))
def stamp(text,x,y,z,size,m):
 b.ops.object.text_add(location=(x,y,z));d=b.context.object.data;d.body=text;d.size=size;d.align_x='CENTER';d.align_y='CENTER';d.extrude=.001
 finish(m,0)
def part(name,pivot=(0,0,0)):
 b.ops.object.select_all(action='DESELECT')
 for o in sc.objects:
  if o.get('packed'):continue
  o.select_set(True);b.context.view_layer.objects.active=o
 b.ops.object.convert(target='MESH');b.ops.object.join();o=b.context.object;o.name=name;o['packed']=True
 sc.cursor.location=pivot;b.ops.object.origin_set(type='ORIGIN_CURSOR')

import numpy as np
b.context.preferences.filepaths.save_version=0
out=root.parent/'game/assets/models/ember'
rng=np.random.default_rng(404)
def noise(n):
 a=rng.normal(size=(n,n))
 t=np.arange(512)*n/512
 i=t.astype(int)
 f=t-i
 a=a[:,i]*(1-f)+a[:,(i+1)%n]*f
 return a[i,:]*(1-f[:,None])+a[(i+1)%n,:]*f[:,None]
wear=sum(noise(n)*q for n,q in [(5,.45),(19,.38),(70,.34),(172,.24),(512,.22)])
for mat in [gun,nickel,bronze,yellow,dark]:
 rgb=np.array(mat.diffuse_color[:3])
 tex=np.ones((512,512,4),dtype=np.float32)
 color=rgb*np.clip(1+wear[:,:,None]*.38,.35,1.6)
 k=np.clip((wear-1.03)*1.8,0,.85)[:,:,None]
 tex[:,:,:3]=np.clip(color*(1-k)+np.array([.14,.057,.021])*k,0,1)**.4545
 im=b.data.images.new(mat.name+' Patina',width=512,height=512)
 im.pixels.foreach_set(tex.ravel());im.pack()
 nt=mat.node_tree;n=nt.nodes.new('ShaderNodeTexImage');n.image=im
 nt.links.new(n.outputs[0],nt.nodes.get('Principled BSDF').inputs['Base Color'])
def project():
 for o in sc.objects:
  if o.type!='MESH':continue
  mesh=o.data;uv=mesh.uv_layers.active or mesh.uv_layers.new()
  for f in mesh.polygons:
   axis=max(range(3),key=lambda j:abs(f.normal[j]))
   for j in f.loop_indices:
    p=mesh.vertices[mesh.loops[j].vertex_index].co
    uv.data[j].uv=(p[(axis+1)%3]*.57+.5,p[(axis+2)%3]*.57+.5)
def export(name):
 project()
 b.ops.object.select_all(action='SELECT')
 b.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',use_selection=True,export_animations=False)
def render(name,pos,aim,size):
 for xyz,energy,tint in [((-4,-4,6),800,(1,.86,.72)),((3,4,5),1050,(.64,.78,1)),((-3,5,-2),600,(1,.71,.42))]:
  b.ops.object.light_add(type='AREA',location=Vector(aim)+Vector(xyz)*size);o=b.context.object;o.data.energy=energy*size**2;o.data.color=tint;o.data.size=4*size;o.rotation_euler=(Vector(aim)-o.location).to_track_quat('-Z','Y').to_euler()
 b.ops.object.camera_add(location=pos);sc.camera=b.context.object;sc.camera.rotation_euler=(Vector(aim)-sc.camera.location).to_track_quat('-Z','Y').to_euler()
 sc.world=b.data.worlds.new('Studio');sc.world.color=(.047,.057,.073)
 sc.render.engine='CYCLES';sc.cycles.samples=6;sc.render.resolution_x=1200;sc.render.resolution_y=760;sc.render.resolution_percentage=100
 sc.render.filepath='//'+name+'.png'
 sc.render.fps=24;sc.frame_start=1;sc.frame_end=324;sc.frame_set(1)
 b.ops.wm.save_as_mainfile(filepath=str(root/(name+'.blend')))
 b.ops.render.render(write_still=True)
def bolt(x,y,z,r):
 disc(x,y,z,r,.028,nickel,12);disc(x,y,z+.016,r*.53,.008,dark,6)
box(0,0,-.126,3.64,1.99,.38,gun,.09)
box(0,0,.079,3.49,1.88,.07,nickel,.029)
box(0,0,.124,3.43,1.82,.065,dark,.027)
for side in [-1,1]:
 box(0,side*.906,.164,3.34,.045,.037,bronze)
 for x in [-1.67,-.1,1.66]:
  disc(x,side*.824,.171,.047,.039,nickel,8);disc(x,side*.824,.195,.021,.012,dark,6)
for r,z,m in [(.778,.18,gun),(.715,.225,nickel),(.674,.25,bronze),(.641,.265,dark)]:
 disc(-.865,0,z,r,.065,m,96)
for i in range(43):
 a=pi*(1.16-1.32*i/42);c=red if i<10 else green if 23<=i<=32 else white
 box(-.865+.543*cos(a),.543*sin(a),.308,.091 if i%3==0 else .047,.022,.012,c,.002,a)
for i in range(10):
 a=i*pi/5;disc(-.865+.747*cos(a),.747*sin(a),.222,.019,.02,nickel,8)
stamp('REACTOR',-.865,-.217,.307,.126,white)
stamp('BUS   /   04',-.865,-.36,.308,.072,nickel)
disc(-1.48,.65,.194,.083,.063,gun);disc(-1.48,.65,.242,.051,.043,lit)
box(.852,0,.173,1.446,1.514,.099,gun,.038)
box(.852,0,.237,1.218,1.147,.094,dark,.033)
for i in range(8):
 x=.39+i*.133
 box(x,0,.306,.078,.75,.068,bronze)
 for s in [-1,1]:box(x,s*.592,.289,.074,.36,.096,nickel)
for x in [.181,1.505]:
 for i in range(10):box(x,-.45+.10*i,.249,.089,.053,.056,nickel)
# 檢修窗法蘭與保護桿
for sign in [-1,1]:
 box(sign*1.79,sign*.23,-.148,.62,1.46,.16,nickel,.072)
 for y in [-.55,.55]:bolt(sign*1.96,sign*.23+y,-.057,.047)
box(.55,1.013,.089,.36,.29,.42,gun,.036)
disc(.55,1.013,.334,.113,.136,nickel)
box(-.24,1.013,.444,1.76,.18,.133,nickel,.023)
box(-.24,1.013,.372,1.59,.139,.053,dark)
bolt(.55,1.013,.518,.061)
# 端子與金屬軟管護套
for i in range(17):
 o=disc(1.59+i*.034,0,.264,.092 if i%2 else .106,.038,gun if i%2 else nickel,16);o.rotation_euler.y=pi/2
for x in [1.56,1.76]:
 o=disc(x,0,.264,.134,.113,bronze,6);o.rotation_euler.y=pi/2
part('ReactorFrame')
box(-.666,0,.337,.658,.044,.034,white)
disc(-.865,0,.365,.103,.054,bronze);disc(-.865,0,.401,.052,.026,nickel)
box(-.477,0,.357,.212,.017,.008,red)
part('Needle',(-.865,0,.337))
for s,name in [(-1,'LowerLatch'),(1,'UpperLatch')]:
 for i in range(4):
  x=.395+i*.302
  box(x,s*.445,.394,.201,.27,.198,bronze,.027)
  box(x,s*.409,.519,.196,.266,.072,nickel,.018)
  box(x,s*.377,.561,.122,.047,.018,yellow)
 part(name,(.85,s*.45,.4))
box(.85,0,.401,1.225,.746,.154,gun,.041)
box(.85,0,.496,1.013,.45,.053,bronze,.023)
box(.85,0,.534,.91,.366,.042,dark)
for i in range(7):box(.52+i*.11,0,.572,.056,.274,.059,nickel)
for x in [.445,1.255]:
 box(x,0,.563,.113,.342,.028,nickel)
 for y in [-.28,.28]:bolt(x,y,.489,.029)
part('Connector',(.85,0,.4))
# 滑軌式機械臂，端部由導桿推入接頭
box(.85,-1.029,.51,.772,.344,1.42,gun,.049)
for x in [.61,1.09]:disc(x,-1.012,.893,.095,.903,nickel)
part('Guide')
box(.85,-.521,.932,.475,1.348,.241,yellow,.05)
box(.85,-.475,1.066,.285,1.096,.044,gun)
for i in range(5):box(.85,-.823+i*.121,1.098,.188,.042,.023,nickel)
disc(.85,0,.759,.183,.336,gun)
disc(.85,0,.636,.153,.058,nickel)
for x in [.747,.953]:
 for y in [-.94,-.018]:bolt(x,y,1.097,.024)
for x in [.61,1.09]:bolt(x,-1.012,1.072,.054)
part('Ram',(.85,0,.932))

export('reactor_bus_04')
for name,poses in {
 'Ram':[(1,.398),(49,.398),(77,.042),(84,0),(105,0),(128,.398)],
 'Connector':[(1,.398),(49,.398),(77,.042),(84,0)],
 'UpperLatch':[(1,.212),(85,.212),(99,.012),(102,0)],
 'LowerLatch':[(1,-.212),(85,-.212),(99,-.012),(102,0)],
 'Needle':[(1,185.4),(83,185.4),(86,181),(92,185.4),(240,185.4),(264,46),(272,55),(280,53)]
}.items():
 o=b.data.objects[name];idx=1 if 'Latch' in name else 2;rot=name=='Needle';prop='rotation_euler' if rot else 'location';v=getattr(o,prop);base=v[idx]
 for frame,x in poses:
  v[idx]=x*pi/180 if rot else base+x;o.keyframe_insert(data_path=prop,index=idx,frame=frame)
render('reactor_bus_04',(1.41,-3.45,6.59),(0,0,.28),.79)
