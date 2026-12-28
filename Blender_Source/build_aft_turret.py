"""場 06 艦尾雙砲。暫定外觀。僅供 Blender 背景模式建置。"""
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
# 虛構的餘燼號校準組。炮座、轉台與俯仰組分件。
def axle(x,y,z,r,h,m,axis):
 o=disc(x,y,z,r,h,m,24);o.rotation_euler[axis]=pi/2
def stud(x,y,z,r=.04):
 axle(x,y,z,r,.035,nickel,1);axle(x+.02,y,z,r*.5,.012,dark,1)
cyan=metal('Ion glass',(.006,.32,.82),.17,.18,1.48)
ice=metal('Lens core',(.26,.91,1),.15,.2,3)
blue=metal('Blue ceramic',(.008,.085,.165),.56,.28,.7)
def shell(x,y,z,w,l,h,k,m):
 pts=[(-w+k,h),(w-k,h),(w,h-k),(w,-h+k),(w-k,-h),(-w+k,-h),(-w,-h+k),(-w,h-k)]
 mesh=b.data.meshes.new('Shield')
 mesh.from_pydata([(x+a,y+b,z+c) for b in [-l/2,l/2] for a,c in pts],[],[list(range(7,-1,-1)),list(range(8,16))]+[(i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8)])
 o=b.data.objects.new('Shield',mesh);sc.collection.objects.link(o);mesh.materials.append(m)
 mod=o.modifiers.new('倒角','BEVEL');mod.width=.014;mod.segments=2
box(0,0,-.152,1.99,2.01,.46,gun,.072)
box(0,0,.064,1.97,2,.074,nickel,.041)
for x in [-.866,.866]:
 for y in [-.87,.87]:bolt(x,y,.118,.064)
for z,r,h,m in [(.124,.944,.087,gun),(.198,.874,.158,gun),(.275,.85,.052,nickel),(.327,.788,.077,dark),(.4,.769,.066,bronze)]:disc(0,0,z,r,h,m,80)
for i in range(16):
 a=2*pi*i/16
 box(.878*cos(a),.878*sin(a),.183,.214,.112,.151,nickel,.016,a)
 bolt(.889*cos(a),.889*sin(a),.26,.033)
disc(0,0,.396,.764,.027,gun,80)
part('DeckSocket')
disc(0,0,-.167,.548,1.151,gun,64)
for i in range(12):
 a=i*pi/6
 box(.55*cos(a),.55*sin(a),-.15,.053,.083,1.1,nickel,.008,a)
for z in [.313,.214,-.394]:disc(0,0,z,.584,.06,bronze,64)
disc(0,0,.371,.659,.089,dark,64)
part('Riser')
disc(0,0,.47,.768,.114,dark,80)
for i in range(92):
 a=2*pi*i/92
 box(.768*cos(a),.768*sin(a),.471,.041,.029,.098,nickel,.004,a)
disc(0,0,.537,.774,.042,nickel,80)
disc(0,0,.562,.714,.034,gun,64)
part('Turntable')
for s in [-1,1]:
 box(s*.528,0,.653,.186,1.02,.135,gun,.022)
 box(s*.533,-.114,.925,.128,.54,.619,gun,.033)
 o=box(s*.533,.23,.924,.143,.216,.769,nickel,.017);o.rotation_euler.x=.697
 for r,x,m in [(.29,.545,gun),(.24,.631,nickel),(.2,.672,dark),(.169,.684,nickel),(.129,.708,gun)]:axle(s*x,0,1.254,r,.064,m,1)
 for i in range(6):
  a=pi*i/3
  axle(s*.745,.102*cos(a),1.254+.102*sin(a),.014,.023,nickel,1)
 for y in [-.338,.361]:stud(s*.62,y,.643)
 axle(s*.638,-.158,.806,.09,.127,dark,1)
 axle(s*.718,-.158,.806,.052,.089,red,1)
 b.ops.mesh.primitive_torus_add(major_radius=.077,minor_radius=.013,location=(s*.762,-.158,.729),rotation=(0,pi/2,0));finish(nickel,0)
 box(s*.612,.009,.83,.049,.099,.043,lit)
part('Azimuth')
shell(0,-.146,1.254,.478,1.688,.414,.169,gun)
shell(0,-.986,1.254,.435,.16,.365,.135,nickel)
shell(0,-1.08,1.254,.359,.096,.292,.099,dark)
shell(0,.644,1.254,.48,.102,.412,.174,nickel)
for s in [-1,1]:
 box(s*.481,-.649,1.253,.027,.512,.265,dark,.013)
 for i in range(3):
  o=box(s*.502,-.797+i*.136,1.253,.014,.085,.188,yellow,.004);o.rotation_euler.x=-.498
 for y in [-.877,-.409,.551]:
  for z in [1.09,1.423]:axle(s*.493,y,z,.024,.03,nickel,1)
 for i in range(11):
  a=i*pi/20
  axle(s*.31,-.594-.335*cos(a),.962-.212*sin(a),.059,.064,bronze if i%4==0 else dark,0)
box(0,-.129,1.673,.699,1.017,.038,dark)
for i in range(10):
 shell(0,-.587+i*.103,1.637,.412,.053,.123,.103,nickel)
box(0,-.13,1.757,.292,1.104,.066,gun,.015)
for i in range(9):box(0,-.56+i*.106,1.797,.255,.046,.036,dark)
for y,r,l,m in [(.752,.402,.163,dark),(.848,.386,.077,nickel),(.927,.334,.114,gun),(1.454,.239,1.018,blue),(1.956,.345,.235,nickel),(2.13,.332,.127,gun),(2.201,.308,.055,nickel),(2.238,.273,.032,dark),(2.26,.229,.027,blue),(2.279,.205,.018,cyan),(2.294,.166,.018,blue),(2.304,.133,.011,cyan),(2.313,.079,.008,ice)]:
 axle(0,y,1.254,r,l,m,0)
for i in range(6):
 y=1.018+i*.142
 axle(0,y,1.254,.278,.098,cyan,0)
 axle(0,y+.071,1.254,.298,.042,nickel,0)
for i in range(4):
 a=i*pi/2
 for y,w,l,h,m in [(1.461,.083,1.2,.129,gun),(1.461,.044,.97,.069,nickel),(.975,.119,.171,.178,gun),(1.973,.112,.242,.159,gun)]:
  r=.337 if m==gun else .38
  o=box(r*cos(a),y,1.254+r*sin(a),w,l,h,m,.012);o.rotation_euler.y=-a
for i in range(24):
 a=i*pi/12
 axle(.29*cos(a),2.228,1.254+.29*sin(a),.011,.018,dark,0)
box(0,1.455,1.641,.107,.363,.031,gun)
part('Barrel',(0,0,1.254))
# 俯仰軸升起時讓砲管避開轉台頂面
for s in [-1,1]:
 box(s*.533,-.055,.748,.132,.693,.411,gun,.033)
 box(s*.533,.285,.762,.149,.12,.399,nickel)
box(0,0,.589,.59,.709,.058,gun)
part('Supports')
for name in ['Azimuth','Barrel']:
 o=b.data.objects[name];o.location.z+=.305
export('ember_aft_turret')
arm=b.data.objects['Barrel'];arm.parent=b.data.objects['Turntable']
b.data.objects['Azimuth'].parent=arm.parent
b.data.objects['Supports'].parent=arm.parent
for frame,height in [(1,0),(69,0),(100,1.06),(258,1.06),(286,0)]:
 for name in ['Riser','Turntable']:
  o=b.data.objects[name];o.location.z=height;o.keyframe_insert(data_path='location',index=2,frame=frame)
from math import atan2,hypot
for frame,x,z,w in [(1,1,1,0),(46,1,1,0),(89,5.45,-.38,0),(120,5.45,-.38,1),(162,5,1.12,1),(180,5,1.12,1),(207,4.55,1.44,1),(239,4.55,1.44,1),(267,4.55,1.44,0),(289,1,1,0)]:
 arm.parent.rotation_euler.z=pi*.75-atan2(x,-z)
 arm.rotation_euler.x=-atan2(6.31,hypot(x,z))*w
 arm.parent.keyframe_insert(data_path='rotation_euler',index=2,frame=frame)
 arm.keyframe_insert(data_path='rotation_euler',index=0,frame=frame)
render('ember_aft_turret',(5.48,4.86,3.989),(0,.397,1.039),.81)
