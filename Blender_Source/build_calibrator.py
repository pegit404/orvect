"""場 06 武器校準。暫定外觀。僅供 Blender 背景模式建置。"""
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
box(0,0,-.157,1.53,1.85,.502,gun,.087)
box(0,0,.093,1.49,1.79,.094,nickel,.039)
for x in [-.64,.64]:
 for y in [-.76,.76]:bolt(x,y,.152,.053)
for z,r,m in [(.185,.721,dark),(.238,.716,bronze),(.313,.668,gun),(.37,.578,nickel)]:disc(0,0,z,r,.09,m,64)
for i in range(32):
 a=pi*i/16
 box(.657*cos(a),.657*sin(a),.313,.071,.065,.095,nickel,.005,a)
part('DeckSocket')
disc(0,0,.445,.646,.127,gun,64)
for s in [-1,1]:
 box(s*.477,0,.865,.224,.946,.792,gun,.055)
 box(s*.566,0,.806,.15,.749,.604,yellow,.028)
 for r,x,m in [(.398,.473,gun),(.322,.588,nickel),(.267,.633,dark),(.207,.659,bronze),(.15,.692,gun)]:
  axle(s*x,0,1.27,r,.098,m,1)
 for i in range(8):
  a=i*pi/4;stud(s*.644,.291*cos(a),1.27+.291*sin(a),.025)
 for y in [-.28,.28]:stud(s*.65,y,.624)
# 保險栓和常亮的鎖定燈
axle(.687,0,.751,.123,.15,gun,1)
axle(.789,0,.751,.081,.106,red,1)
b.ops.mesh.primitive_torus_add(major_radius=.118,minor_radius=.02,location=(.837,0,.637),rotation=(0,pi/2,0));finish(nickel,0)
box(.666,.278,.794,.051,.194,.092,lit)
box(.666,-.278,.794,.051,.194,.092,lit)
part('Azimuth')
box(0,-.081,1.27,.702,1.47,.672,gun,.095)
box(0,-.086,1.617,.584,1.309,.095,nickel,.029)
for i in range(8):box(0,-.577+i*.102,1.676,.406,.056,.026,dark)
for x in [-.245,.245]:
 for y in [-.64,.46]:bolt(x,y,1.675,.03)
for y,r,l,m in [(.664,.307,.287,dark),(.84,.282,.17,nickel),(1.36,.204,1.05,gun),(1.039,.245,.096,bronze),(1.76,.235,.106,nickel),(2.023,.26,.409,dark),(2.17,.275,.135,nickel),(2.252,.219,.052,gun),(2.282,.171,.022,dark)]:
 axle(0,y,1.27,r,l,m,0)
for s in [-1,1]:
 box(s*.225,1.39,1.27,.124,.79,.314,gun,.03)
 box(s*.291,1.39,1.27,.031,.697,.203,nickel)
 for j in range(4):box(s*.317,1.2+j*.129,1.27,.022,.064,.17,dark)
 for j in range(3):box(s*.269,1.918+j*.089,1.27,.039,.05,.21,yellow)
box(0,1.337,1.475,.139,.762,.06,bronze)
part('Barrel',(0,0,1.27))
export('ember_calibrator')
arm=b.data.objects['Barrel'];arm.parent=b.data.objects['Azimuth']
from math import atan2,hypot
for frame,x,z,w in [(1,0,1,0),(46,0,1,0),(89,5.1,.48,0),(120,5.1,.48,1),(162,4.65,1.98,1),(180,4.65,1.98,1),(207,4.2,2.3,1),(239,4.2,2.3,1),(267,4.2,2.3,0),(289,0,1,0)]:
 arm.parent.rotation_euler.z=-atan2(x,z)
 arm.rotation_euler.x=-atan2(5.4,hypot(x,z))*w
 arm.parent.keyframe_insert(data_path='rotation_euler',index=2,frame=frame)
 arm.keyframe_insert(data_path='rotation_euler',index=0,frame=frame)
render('ember_calibrator',(5.63,4.6,4.34),(0,.52,.92),.82)
