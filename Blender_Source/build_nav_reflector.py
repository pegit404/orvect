"""場 05 分瓣天線。暫定外觀。僅供 Blender 背景模式建置。"""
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
 sc.render.fps=24;sc.frame_start=1;sc.frame_end=324;sc.frame_set(75)
 b.ops.wm.save_as_mainfile(filepath=str(root/(name+'.blend')))
 b.ops.render.render(write_still=True)
def bolt(x,y,z,r):
 disc(x,y,z,r,.028,nickel,12);disc(x,y,z+.016,r*.53,.008,dark,6)
box(0,0,-.04,2.32,1.72,.32,gun,.07)
box(0,0,.12,2.2,1.59,.065,nickel,.03)
box(0,0,.17,2.12,1.5,.06,dark,.022)
for x in [-.98,.98]:
 for y in [-.66,.66]:bolt(x,y,.21,.049)
for i in range(7):box(.63,-.51+i*.105,.23,.45,.053,.06,nickel)
for r,z,m in [(.56,.24,gun),(.5,.302,bronze),(.46,.355,nickel),(.39,.396,dark)]:
 disc(0,0,z,r,.078,m,64)
for i in range(12):bolt(.43*cos(pi*i/6),.43*sin(pi*i/6),.395,.026)
box(-.69,-.34,.315,.27,.41,.25,gun,.025)
box(-.69,-.54,.32,.235,.04,.2,bronze)
part('Deck')
for i in range(5):box(-.69,-.61-.067*i,.315,.207,.067,.17,[nickel,yellow,gun,gun,nickel][i])
part('Plug')
cyan=metal('Signal cyan',(.025,.68,.78),.24,.24,2)
for r,z,m in [(.398,.455,gun),(.367,.509,cyan),(.36,.534,gun),(.246,.64,nickel),(.222,1.057,gun),(.19,1.15,bronze)]:disc(0,0,z,r,.082,m)
box(0,0,.835,1.87,.435,.531,gun,.047)
for x in [-.88,.88]:
 box(x,0,.835,.126,.46,.55,yellow,.018)
 for z in [.64,1.03]:
  o=disc(x,-.238,z,.038,.032,nickel,8);o.rotation_euler.x=pi/2
for side in [-1,1]:
 box(0,.223*side,.83,1.617,.037,.442,nickel)
 box(0,.247*side,.832,1.571,.028,.405,dark)
 for i in range(17):
  for j in range(4):
   box((i-8)*.09,side*.271,.695+j*.09,.068,.035,.068,cyan if j==1 and i%3==1 else gun,.006)
for x in [-.68,-.55,.55,.68]:disc(x,0,1.155,.034,.134,bronze,12)
for x in [-.58,.58]:box(x,0,.372,.146,.34,.395,gun)
part('Console')
def tube(a,c,r,mat):
 a,c=Vector(a),Vector(c)
 o=disc(*((a+c)/2),r,(a-c).length,mat,16)
 o.rotation_euler=(c-a).to_track_quat('Z','Y').to_euler()
def petal(name,verts,mat):
 me=b.data.meshes.new(name);me.from_pydata(verts,[],[[0,1,2,3]])
 o=b.data.objects.new(name,me);sc.collection.objects.link(o);me.materials.append(mat)
 mod=o.modifiers.new('厚度','SOLIDIFY');mod.thickness=.033
 mod=o.modifiers.new('磨邊','BEVEL');mod.width=.009;mod.segments=2
for z,h,r,m in [(1.555,1.0,.112,gun),(1.41,.49,.123,nickel),(1.78,.16,.164,bronze),(1.91,.23,.186,gun)]:
 disc(0,0,z,r,h,m,24)
h=2.206
def pt(i,t):
 a=2*pi*i/8+pi/8
 return Vector((.833*t*cos(a),.057-.308*t*t,h+.559*t*sin(a)))
for i in range(8):
 for j,(u,v) in enumerate([(.195,.588),(.611,1.0)]):
  corners=[pt(i+.023,u),pt(i+.977,u),pt(i+.977,v),pt(i+.023,v)]
  petal('Reflector',corners,gun if j==0 else nickel)
  tube(corners[2],corners[3],.018,bronze if i in [1,5] else gun)
  for a in [.12,.88]:
   p=pt(i+a,v)
   tube(p,p+Vector((0,-.021,0)),.018,dark)
 tube(pt(i,.145),pt(i,.606),.021,gun)
 tube(pt(i,.606),pt(i,1),.021,gun)
 if i%2==0:tube(pt(i,.84),Vector((0,-.439,h)),.018,nickel)
for y,r,l,m in [(.076,.205,.202,gun),(-.043,.173,.061,nickel),(-.085,.132,.037,cyan),(-.126,.108,.061,dark),(-.269,.046,.31,nickel),(-.429,.087,.115,gun),(-.499,.058,.042,cyan)]:
 tube((0,y-l/2,h),(0,y+l/2,h),r,m)
disc(0,0,1.68,.145,.112,gun,24)
part('ArrayHead')
box(0,.654,1.076,2.04,.104,1.36,gun,.046)
for s in [-1,1]:
 box(0,.655,1.076+s*.591,2.06,.143,.087,yellow)
 for i in range(9):box((i-4)*.223,.732,1.076+s*.591,.092,.016,.085,dark,.003,-.21)
box(0,.713,1.08,1.83,.04,.83,dark)
for i in range(9):box((i-4)*.181,.74,1.08,.083,.038,.73,nickel)
box(.95,.659,1.077,.24,.22,.393,bronze)
for x in [-.43,.43]:box(x,.65,.395,.156,.19,.156,gun)
part('Shield')
box(3.66,.65,1.08,1.32,.41,.44,yellow,.058)
box(3.67,.65,.55,.51,.44,1.04,gun)
box(3.67,.65,.063,.71,.64,.18,nickel)
for i in range(6):box(3.29+i*.146,.86,1.08,.057,.025,.245,gun)
for x in [3.23,4.09]:
 for y in [.51,.79]:bolt(x,y,1.306,.036)
box(3.67,.419,1.08,.406,.065,.361,gun,.027)
for r,y,m in [(.128,.366,nickel),(.09,.328,dark),(.053,.304,bronze)]:
 tube((3.67,y,1.08),(3.67,y+.046,1.08),r,m)
box(2.28,.65,-.04,3.19,.51,.19,gun,.04)
box(3.67,.65,-.3,.56,.5,.63,gun)
box(1.28,.65,.319,3.47,.115,.135,nickel)
for x in [-.37,1,2.83]:box(x,.65,.2,.133,.122,.35,gun)
part('Mount')
for z in [.986,1.174]:
 o=disc(2.38,.653,z,.069,2.56,nickel,20);o.rotation_euler.y=pi/2
part('Pistons',(3.66,.65,1.08))
box(1.147,.655,1.08,.183,.35,.403,gun)
for s in [-1,1]:box(.986,.65+s*.144,1.08,.312,.079,.21,yellow)
part('Gripper')
o=b.data.objects['Pistons']
b.ops.object.select_all(action='DESELECT');o.select_set(True);b.context.view_layer.objects.active=o
b.ops.object.transform_apply(location=False,rotation=True,scale=False)
export('nav_reflector')
for name,axis,poses in [('Plug',1,[(1,-.32),(38,-.32),(55,0)]),('ArrayHead',2,[(1,-.41),(55,-.41),(75,0)]),('Gripper',0,[(1,2.04),(145,2.04),(165,0),(170,0),(202,2.04)]),('Shield',0,[(1,0),(170,0),(202,2.04)])]:
 o=b.data.objects[name]
 for f,v in poses:o.location[axis]=v;o.keyframe_insert(data_path='location',index=axis,frame=f)
o=b.data.objects['ArrayHead']
for f,v in [(75,0),(94,3.42),(102,2.97),(110,pi)]:
 o.rotation_euler.z=v;o.keyframe_insert(data_path='rotation_euler',index=2,frame=f)
o=b.data.objects['Pistons']
# 伸縮桿以固定端為軸，轉換為世界軸後調整長度。
b.ops.object.select_all(action='DESELECT');o.select_set(True);b.context.view_layer.objects.active=o
b.ops.object.transform_apply(location=False,rotation=True,scale=False)
for f,v in [(1,.19),(145,.19),(165,1),(170,1),(202,.19)]:o.scale.x=v;o.keyframe_insert(data_path='scale',index=0,frame=f)
sc.frame_set(75)
render('nav_reflector',(-2.1,-8.06,4.05),(1.39,.1,1.22),.83)
