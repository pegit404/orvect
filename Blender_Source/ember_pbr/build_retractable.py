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
# 在原點附近插入升降架。先縮回內層套管，再將模組降至裝甲下。
def lift(name,items,pivot,depth,start,end,compact=1.0):
 ctrl=b.data.objects.new(name,None)
 items[0].users_collection[0].objects.link(ctrl)
 ctrl.empty_display_size=.12
 pivot=Vector(pivot)
 ctrl.location=pivot
 b.context.view_layer.update()
 for item in items:
  original=item.matrix_world.copy()
  item.parent=ctrl
  item.matrix_parent_inverse=Matrix.Identity(4)
  item.matrix_basis=Matrix.Translation(-pivot)@original
 for f in range(1,161):
  t=max(0,min(1,(min(f,161-f)-start)/(end-start)))
  u=t*t*(3-2*t)
  ctrl.location=pivot-Vector((0,0,depth*(1-u)))
  ctrl.scale=(1,1,compact+(1-compact)*u)
  ctrl.keyframe_insert(data_path='location',frame=f)
  if compact!=1:ctrl.keyframe_insert(data_path='scale',frame=f)
 return ctrl
for i,(dist,begin,finish) in enumerate([(.34,8,22),(.49,14,32),(.76,21,42),(1.64,27,56)]):
 lift('MastLift_'+str(i),[ob['07_Mast_'+str(i)]],(.53,-1.424,.87),dist,begin,finish)
lift('CoreLift',[ob['01_AI_Core']],(0,-.397,.45),.50,6,40,.82)
lift('SignalLift',[ob['02_Guidance']],(0,0,0),.36,30,63)
lift('RadarLift',[ob['04_Navigation']],(0,2.12,.8),.71,12,55,.28)
lift('ReactorLift',[ob['05_Reactor']],(-2.65,-1.4,.55),.59,5,45,.26)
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
b.ops.wm.save_as_mainfile(filepath=str(out/'ember_retractable.blend'))
assert 'FINISHED' in b.ops.export_scene.gltf(filepath=str(out/'ember_retractable.glb'),export_format='GLB',export_animations=True,export_animation_mode='SCENE',export_anim_scene_split_object=False,export_nla_strips_merged_animation_name='DeckCycle',export_frame_range=True,export_force_sampling=True,export_tangents=True)
