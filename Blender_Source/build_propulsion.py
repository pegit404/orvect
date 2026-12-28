"""場 04 雙引擎模組。暫定外觀。僅供 Blender 背景模式建置。"""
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
dark=metal('Ceramic',(.003,.004,.005),.24)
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
 from mathutils import Quaternion
 sc.camera.rotation_euler=(sc.camera.rotation_euler.to_quaternion() @ Quaternion((0,0,1),-2.48)).to_euler()
 sc.world=b.data.worlds.new('Studio');sc.world.color=(.047,.057,.073)
 sc.render.engine='CYCLES';sc.cycles.samples=6;sc.render.resolution_x=1200;sc.render.resolution_y=760;sc.render.resolution_percentage=100
 sc.render.filepath='//'+name+'.png'
 sc.render.fps=60;sc.frame_start=1;sc.frame_end=810;sc.frame_set(1)
 b.ops.wm.save_as_mainfile(filepath=str(root/(name+'.blend')))
 b.ops.render.render(write_still=True)
def bolt(x,y,z,r):
 disc(x,y,z,r,.028,nickel,12);disc(x,y,z+.016,r*.53,.008,dark,6)
def rim(r,z,w,m):
 b.ops.mesh.primitive_torus_add(major_radius=r,minor_radius=w,major_segments=96,minor_segments=10,location=(0,0,z));finish(m,0)
def radial(i,n,r,z,length,width,h,m,angle=0):
 a=2*pi*i/n
 return box(r*cos(a),r*sin(a),z,length,width,h,m,.009,a+angle)
disc(0,0,-.078,1.45,.08,dark,96)
for r,z,w,m in [(1.41,.06,.074,gun),(1.35,.225,.04,nickel),(1.53,.101,.043,nickel),(1.46,.272,.022,bronze),(1.23,.001,.024,nickel),(.87,.03,.035,gun)]:rim(r,z,w,m)
for i in range(28):
 radial(i,28,1.458,.157,.206,.308,.207,gun if i%4 else nickel)
 radial(i,28,1.468,.27,.171,.269,.028,nickel if i%4 else gun)
 a=i*pi/14;bolt(1.459*cos(a),1.459*sin(a),.295,.035)
 radial(i,28,.855,.013,1.05,.054,.069,gun,.22)
part('Shroud')
for i in range(16):
 radial(i,16,.814,.134,1.011,.153,.071,nickel,.12)
 radial(i,16,.814,.176,.925,.112,.022,gun,.12)
 radial(i,16,.814,.191,.845,.071,.012,nickel,.12)
 radial(i,16,.655,.204,.054,.171,.036,bronze,.12)
rim(.66,.115,.031,nickel)
for r,z,m in [(.396,.14,gun),(.34,.22,nickel),(.293,.262,dark),(.245,.294,bronze)]:disc(0,0,z,r,.086,m,64)
b.ops.mesh.primitive_uv_sphere_add(segments=40,ring_count=20,radius=.235,location=(0,0,.309));finish(nickel,0)
for i in range(12):bolt(.311*cos(i*pi/6),.311*sin(i*pi/6),.273,.024)
part('Turbine')
export('ember_turbine')
# 外筒、供能管和維修箍
disc(0,0,-3.17,1.14,6.25,dark,64)
for z,r,h,m in [(-.19,1.54,.28,gun),(-2.96,1.45,2.54,gun),(-4.94,1.24,1.34,nickel),(-5.96,1.35,.88,gun)]:
 disc(0,0,z,r,h,m,64)
 for end in [-1,1]:
  disc(0,0,z+end*h*.446,r+.051,.117,nickel,64)
  rim(r,z+end*h*.36,.034,bronze)
for i in range(16):
 a=i*pi/8;x=1.286*cos(a);y=1.286*sin(a)
 disc(x,y,-1,.086,1.47,nickel,16)
 for z in [-.48,-1.42,-1.63]:disc(x,y,z,.134,.134,gun,12)
 radial(i,16,1.445,-2.96,.104,.52,1.98,nickel if i%4 else gun)
 radial(i,16,1.36,-5.98,.085,.46,.604,gun)
for x in [-.22,.22]:
 disc(x,1.533,-2.3,.061,3.99,bronze,16)
 for z in [-.4,-1.81,-3.55,-4.11]:disc(x,1.533,z,.093,.132,nickel,16)
part('EngineBody')
project()
for o in list(sc.objects):
 o.location.x=-3.16
 dup=o.copy();sc.collection.objects.link(dup);dup.location.x=3.16;dup.name=o.name+'R'
box(0,0,-3.2,5.08,.6,1.89,gun,.13)
for r,z,h,m in [(1.4,-3.47,5.34,gun),(1.46,-1.09,.31,nickel),(1.31,-.81,.41,gun),(1.18,-.57,.14,nickel),(1.08,-.484,.074,dark),(.93,-.438,.034,gun),(.83,-.41,.032,dark)]:
 o=disc(0,0,z,r,h,m,8);o.scale.y=.67;o.rotation_euler.z=pi/8
for x in [-1,1]:
 box(x,.76,-3.36,.207,.32,4.91,nickel,.038)
 for j in range(6):box(x,.926,-1.44-j*.72,.18,.08,.1,gun)
for j in range(6):box(0,1,-3.2-j*.23,1.39,.18,.124,gun if j!=2 else green)
box(0,1.17,-5.31,1.4,.63,1.35,gun,.15)
box(0,1.49,-5.31,1.1,.08,1.12,bronze,.034)
part('Spine')
project()
export('ember_propulsion')
for sign,name in [(1,'Turbine'),(-1,'TurbineR')]:
 o=b.data.objects[name]
 for frame in range(441,600):
  t=min(1,max(0,((frame-1)/60-7.37)/2.51))
  o.rotation_euler.z=sign*6*pi*t*t*(3-2*t);o.keyframe_insert(data_path='rotation_euler',index=2,frame=frame)
render('ember_propulsion',(8.5,10.7,15.9),(0,0,-2.79),2.15)
