import bpy as b,bmesh,math
from mathutils import Vector,Matrix
from pathlib import Path
out=Path(__file__).resolve().parent
assert Path(b.data.filepath).stem=='ember_prologue'
sc=b.context.scene
sc.frame_start=1;sc.frame_end=160;sc.render.fps=24
ob=b.data.objects
# 只保留左舷的英文艦名，刪除其餘立體字的正反面與側壁。
wing=ob['EmberWings']
bm=bmesh.new();bm.from_mesh(wing.data)
label=next(i for i,m in enumerate(wing.data.materials) if m.name.startswith('艦籍'))
drop=[v for v in bm.verts if v.co.x< -1.86 or v.co.x>0 if v.link_faces and all(f.material_index==label for f in v.link_faces)]
assert drop
bmesh.ops.delete(bm,geom=drop,context='VERTS')
assert all(-1.82<v.co.x<-1.39 for f in bm.faces if f.material_index==label for v in f.verts)
bm.to_mesh(wing.data);bm.free();wing.data.update()
# 天線與套管沿連通面分離，保留原本的 UV 與倒角。
back=ob['EmberDorsal']
bm=bmesh.new();bm.from_mesh(back.data)
groups=[[],[],[],[]];seen=set()
for v in bm.verts:
 if v in seen:continue
 stack=[v];seen.add(v);vs=[]
 while stack:
  a=stack.pop();vs.append(a)
  for e in a.link_edges:
   w=e.other_vert(a)
   if w not in seen:stack.append(w);seen.add(w)
 if all(.36<x.co.x<.70 and -1.6<x.co.y<-1.25 for x in vs):
  peak=max(x.co.z for x in vs)
  groups[sum(peak>z for z in [1.05,1.2,1.6])].extend(vs)
assert all(groups)
bm.verts.index_update()
for i,vs in enumerate(groups):
 obj=back.copy();obj.data=back.data.copy();obj.name='07_Mast_'+str(i)
 back.users_collection[0].objects.link(obj)
 tmp=bmesh.new();tmp.from_mesh(obj.data)
 ids={v.index for v in vs}
 bmesh.ops.delete(tmp,geom=[v for v in tmp.verts if v.index not in ids],context='VERTS')
 tmp.to_mesh(obj.data);tmp.free();obj.data.update()
bmesh.ops.delete(bm,geom=sum(groups,[]),context='VERTS')
bm.to_mesh(back.data);bm.free();back.data.update()
# 各鉸鏈均用真實尺寸轉動，座標取自序章版的裝配位置。
sc.name='DeckFold'
rig=b.data.collections.new('08_Fold_Linkages');sc.collection.children.link(rig)
def finish(name,col,metal):
 m=b.data.materials.new(name);m.use_nodes=True
 bs=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
 bs.inputs['Base Color'].default_value=(*col,1)
 bs.inputs['Metallic'].default_value=metal;bs.inputs['Roughness'].default_value=.36
 return m
steel=finish('Hinge_Steel',(.17,.215,.26),.82)
brass=finish('Hinge_Brass',(.62,.285,.055),.68)
def block(name,at,dims,mat,axle=False):
 if axle:
  b.ops.mesh.primitive_cylinder_add(vertices=24,radius=dims[1]/2,depth=dims[0],location=at,rotation=(0,math.pi/2,0))
 else:
  b.ops.mesh.primitive_cube_add(size=1,location=at)
 a=b.context.object;a.name=name
 if not axle:a.dimensions=dims
 b.ops.object.transform_apply(location=False,rotation=True,scale=True)
 for c in list(a.users_collection):c.objects.unlink(a)
 rig.objects.link(a)
 a.data.materials.append(mat)
 mod=a.modifiers.new('Radius','BEVEL');mod.width=.006;mod.segments=2
 a.modifiers.new('Triangles','TRIANGULATE')
 return a
def pin(name,at,width,r=.045):
 return block(name,at,(width,2*r,2*r),brass,True)
def pivot(name,items,at):
 b.context.view_layer.update()
 a=b.data.objects.new(name,None);rig.objects.link(a)
 a.location=at;a.empty_display_size=.08
 for i in items:
  orig=i.matrix_world.copy();i.parent=a
  i.matrix_parent_inverse=Matrix.Identity(4);i.matrix_basis=Matrix.Translation(-Vector(at))@orig
 return a
def phase(f,s,e):
 t=max(0,min(1,(min(f,161-f)-s)/(e-s)))
 return t*t*(3-2*t)
def hinge(name,items,at,angle,start,end,width):
 a=pivot(name,items+[pin(name+'_Axle',at,width)],at)
 for f in range(1,161):
  a.rotation_euler.x=math.radians(angle)*(1-phase(f,start,end))
  a.keyframe_insert(data_path='rotation_euler',frame=f)
 return a
def platform(name,items,at,depth,start,end,offset):
 # 兩臂相對旋轉，升降台保持水平；肘關節與上臂共用轉軸。
 ctrl=pivot(name,items,at)
 low,high=map(math.radians,(6,68))
 length=depth/(2*(math.sin(high)-math.sin(low)))
 arms=[]
 for side in [-1,1]:
  tag=name+('_L' if side<0 else '_R')
  foot=Vector(at)+Vector((offset*side,0,-2*length*math.sin(high)))
  pair=[]
  for j in range(2):
   k=tag+str(j)
   bar=block(k+'_Bar',foot+Vector((0,length/2,0)),(.055,length,.06),steel)
   pair.append(pivot(k,[bar,pin(k+'_Pin',foot,.095,.044)],foot))
  arms.append((foot,*pair))
 for f in range(1,161):
  t=phase(f,start,end);theta=low+(high-low)*t
  ctrl.location=Vector(at)+Vector((0,0,2*length*(math.sin(theta)-math.sin(high))))
  ctrl.keyframe_insert(data_path='location',frame=f)
  for foot,a,bone in arms:
   a.rotation_euler.x=theta;bone.rotation_euler.x=math.pi-theta
   bone.location=foot+Vector((0,length*math.cos(theta),length*math.sin(theta)))
   for joint in (a,bone):joint.keyframe_insert(data_path='rotation_euler',frame=f)
   bone.keyframe_insert(data_path='location',frame=f)
 return ctrl
mast=hinge('MastPivot',[ob['07_Mast_'+str(i)] for i in (1,2,3)],(.53,-1.424,1.0),87,30,60,.26)
platform('MastBase',[mast,ob['07_Mast_0']],(.53,-1.424,.91),.46,6,29,.105)
platform('CoreCarrier',[ob['01_AI_Core_Hoist_Core']],(0,-.397,.65),.44,6,38,.31)
lights=pivot('LightRails',[ob['02_Guidance']],(0,0,0))
for f in range(1,161):
 lights.location.z=-.36*(1-phase(f,35,62));lights.keyframe_insert(data_path='location',frame=f)
radar=hinge('DishPivot',[ob['04_Navigation_ArrayHead']],(0,2.08,1.4),89,34,61,.64)
guard=hinge('GuardPivot',[ob['04_Navigation_Shield']],(0,2.43,1.06),-88,27,41,1.03)
rack=hinge('RailPivot',[ob['04_Navigation_'+n] for n in ['Gripper','Pistons','Mount']],(.94,2.36,1.0),-84,27,43,.19)
platform('NavCarrier',[ob['04_Navigation'],radar,guard,rack],(0,2.12,.91),1.02,4,26,.34)
service=hinge('PanelPivot',[ob['05_Reactor_'+n] for n in ['Ram','Connector','Guide']],(-2.76,-1.65,.81),-90,26,55,.78)
platform('PanelCarrier',[service,ob['05_Reactor']],(-2.62,-1.38,.68),.69,3,27,.28)
for frame,title in [(1,'收納'),(65,'展開'),(96,'開始收回'),(160,'收納完成')]:
 sc.timeline_markers.new(title,frame=frame)
sc.frame_set(1)
b.ops.object.select_all(action='DESELECT')
b.context.view_layer.objects.active=wing
for screen in b.data.screens:
 for area in screen.areas:
  if area.type=='VIEW_3D':
   v=area.spaces.active;v.overlay.show_overlays=False
   v.region_3d.view_distance=16
   v.region_3d.view_rotation=Vector((12,16,-11)).to_track_quat('-Z','Y')
   v.shading.type='MATERIAL'
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(out/'ember_folding.blend'))
assert 'FINISHED' in b.ops.export_scene.gltf(filepath=str(out/'ember_folding.glb'),export_format='GLB',export_apply=True,export_animations=True,export_optimize_animation_size=True,export_animation_mode='SCENE',export_anim_scene_split_object=False,export_nla_strips_merged_animation_name='DeckCycle',export_frame_range=True,export_force_sampling=True,export_tangents=True)
