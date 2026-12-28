"""第七維修機庫舊化大門。暫定外觀。僅供 Blender 背景模式建置。"""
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
steel=metal('Weathered steel',(.216,.259,.271),.48,.52)
paint=metal('Flaked enamel',(.95,.846,.624),.09,.62)
for mat in [gun,nickel,bronze,yellow,dark,steel,paint]:
 rgb=np.array(mat.diffuse_color[:3])
 tex=np.ones((512,512,4),dtype=np.float32)
 color=rgb*np.clip(1+wear[:,:,None]*.38,.35,1.6)
 k=np.clip((wear-.79)*1.8,0,.85)[:,:,None]
 if mat==paint:
  k=np.clip((wear-.39)*5.5,0,1)[:,:,None]
  color=rgb*np.clip(.9+wear[:,:,None]*.27,.61,1)
 tex[:,:,:3]=np.clip(color*(1-k)+np.array([.081,.027,.008])*k,0,1)**.4545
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
    uv.data[j].uv=(p[(axis+1)%3]*.157+.5,p[(axis+2)%3]*.157+.5)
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
# 正面為 XY 平面，Z 指向機庫內側。左右門扇各自保留原點。
def plate(points,z,depth,m,w=.04):
 mesh=b.data.meshes.new('Panel')
 n=len(points)
 faces=[list(reversed(range(n))),list(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
 mesh.from_pydata([(x,y,k) for k in [z-depth/2,z+depth/2] for x,y in points],[],faces)
 o=b.data.objects.new('Panel',mesh);sc.collection.objects.link(o);mesh.materials.append(m)
 v=o.modifiers.new('磨邊','BEVEL');v.width=w;v.segments=3;v.harden_normals=True
def bar(x,y,X,Y,z,width,d,m):
 box((x+X)/2,(y+Y)/2,z,((x-X)**2+(y-Y)**2)**.5,width,d,m,.025,np.arctan2(Y-y,X-x))
def rivet(x,y,z):
 disc(x,y,z,.074,.052,nickel,8);disc(x,y,z+.031,.035,.021,dark,6)
for s in [-1,1]:
 def leaf(points,z,d,m):
  q=[(s*x,y) for x,y in points]
  plate(q if s==1 else q[::-1],z,d,m)
 leaf([(.024,.01),(9.61,.01),(9.61,9.68),(7.23,12.04),(.024,12.04)],.06,.18,dark)
 for j,(lo,hi) in enumerate([(.18,2.42),(2.52,5.73),(5.83,9.01),(9.12,11.68)]):
  leaf([(.38,lo),(9.21,lo),(6.68 if j==3 else 9.21,hi),(.38,hi)],.215,.143,steel)
  for x in [.64,5.85,7.8]:
   if j==3 and x>6:continue
   for y in [lo+.19,hi-.19]:rivet(s*x,y,.297)
  if j in [1,2]:
   for k in range(2):
    x=1.26+k*3.67
    leaf([(x,lo+.66),(x+.32,lo+.34),(x+3.31,lo+.34),(x+3.31,hi-.61),(x+2.99,hi-.32),(x,hi-.32)],.315,.084,gun)
    leaf([(x+.12,lo+.75),(x+.4,lo+.46),(x+3.19,lo+.46),(x+3.19,hi-.72),(x+2.93,hi-.44),(x+.12,hi-.44)],.37,.046,steel)
    for y in [lo+.64,hi-.63]:rivet(s*(x+1.65),y,.401)
 for x,h in [(.41,11.62),(4.69,11.65),(8.54,9.67)]:
  box(s*x,h/2,.452,.304,h,.272,gun,.048)
  box(s*x,h/2,.6,.12,h,.036,nickel)
  for y in [1.99,5.78,9.05]:
   box(s*x,y,.613,.465,.477,.145,gun,.043)
   rivet(s*x,y,.69)
 for y in [2.46,5.78,9.05]:
  box(s*4.61,y,.436,8.13,.17,.183,gun,.026)
 for i in range(13):
  box(s*(.94+i*.575),.84,.319,.298,.819,.064,yellow,.009,-s*.49)
 for i in range(11):box(s*(1.12+i*.289),10.49,.355,.164,.913,.14,dark,.024,.21*s)
 for y in [1.76,4.11,7.4,10.31]:
  box(s*.19,y,.512,.18,1.52,.16,bronze)
  box(s*.18,y,.612,.054,1.191,.061,lit)
 for y in [3.03,8.52]:
  box(s*.85,y,.675,1.46,.546,.218,gun,.063)
  box(s*.81,y,.806,.79,.273,.084,yellow)
  rivet(s*1.39,y,.804)
 leaf([(.055,4.59),(1.25,4.59),(2.42,5.45),(2.42,6.12),(1.25,6.97),(.055,6.97)],.697,.235,gun)
 leaf([(.093,4.82),(1.23,4.82),(2.17,5.54),(2.17,6.02),(1.23,6.74),(.093,6.74)],.843,.091,steel)
 for i in range(3):bar(s*(.43+i*.34),5.34,s*(.86+i*.34),6.22,.93,.166,.108,yellow)
 for y in [5.04,6.52]:rivet(s*.265,y,.916)
 part('DoorPort' if s==-1 else 'DoorStarboard')
box(0,14.66,1.435,17.28,2.99,.19,gun,.102)
box(0,14.66,1.56,16.97,2.69,.095,dark,.048)
for x in [-8.27,-5.56,-2.78,0,2.78,5.56,8.27]:
 for y in [13.49,15.82]:rivet(x,y,1.615)
for s in [-1,1]:
 box(s*8.08,14.66,1.65,.19,1.61,.058,yellow)
 for y in [13.23,16.08]:box(s*4.11,y,1.551,8.18,.077,.092,bronze)
stamp('HANGAR 07',0,14.63,1.636,2.48,paint)
o=b.context.object;o.data.offset=.039;o.data.extrude=.024;o.data.space_character=1.12
part('HangarName')
export('hangar_gate_07')
render('hangar_gate_07',(0,7.35,41.5),(0,8,.6),3.5)
