import bpy as b, json,math
from mathutils import Matrix,Vector
from pathlib import Path
out=Path(__file__).resolve().parent
game=out.parents[1]/'game'
sc=b.context.scene
assert Path(b.data.filepath).stem=='ember_baked'
body=list(sc.objects)
assert len(body)==5
def config(key):
 return json.loads((game/'data'/(key+'_repair.json')).read_text(encoding='utf8'))
def xyz(v):return Vector((v[0],-v[2],v[1]))
def rz(a):return Matrix.Rotation(math.radians(a),4,'Z')
def tr(v):return Matrix.Translation(xyz(v))
def group(name,mat):
 c=b.data.collections.new(name);sc.collection.children.link(c)
 root=b.data.objects.new(name,None);c.objects.link(root);root.empty_display_size=.25;root.matrix_world=mat
 return c,root
def move(o,c):
 for old in list(o.users_collection):old.objects.unlink(o)
 c.objects.link(o)
def read(key):
 before=set(sc.objects)
 b.ops.import_scene.gltf(filepath=str(game/'assets/models/ember'/(key+'.glb')),import_pack_images=True)
 new=set(sc.objects)-before
 result={}
 for o in new:
  o.animation_data_clear()
  if o.type=='MESH':result[o.name.split('.')[0]]=o
 b.context.view_layer.update()
 return result
def attach(d,c,root,names=None):
 for name,o in list(d.items()):
  if names and name not in names:
   b.data.objects.remove(o,do_unlink=True);continue
  local=o.matrix_world.copy()
  move(o,c);o.name=c.name+'_'+name;o.parent=root;o.matrix_parent_inverse=Matrix.Identity(4);o.matrix_basis=local
# 序章整合模型與飛行版共用原點，去除機庫的縮放和平移。
hangar=read('hangar_07')
space=hangar['EmberHull'].matrix_world.inverted()
assert abs(space.to_scale().x-1/2.12)<.001
c,root=group('01_AI_Core',space)
attach(hangar,c,root,['Hoist_Core','Hoist_Socket'])
bus=read('bus')
for o in bus.values():o.scale=(1,1,1)
b.context.view_layer.update()
c,root=group('02_Guidance',space);attach(bus,c,root)
w=config('weapon')
for side,suffix in [(-1,'Port'),(1,'Starboard')]:
 d=read('ember_aft_turret')
 pos=w['deck'].copy();pos[0]*=side
 c,root=group('03_Turret_'+suffix,space@tr(pos))
 attach(d,c,root)
 base=d['Turntable']
 for k in ['Barrel','Supports','Azimuth']:
  d[k].parent=base
 base.matrix_basis=rz(-side*w['rest_angle'])
nav=config('nav')
d=read('nav_reflector')
c,root=group('04_Navigation',space@tr(nav['deck']))
attach(d,c,root)
d['ArrayHead'].location.z-=nav['lift']
d['Plug'].location.y-=nav['stroke']
d['Gripper'].location.x+=nav['travel']
d['Pistons'].scale.x=1-nav['travel']/nav['rod_length']
p=config('power')
d=read('reactor_bus_04')
c,root=group('05_Reactor',space@tr(p['window'])@rz(p['yaw']))
attach(d,c,root)
for k in ['Ram','Connector']:d[k].location.z+=p['stroke']
d['UpperLatch'].location.y+=p['clearance'];d['LowerLatch'].location.y-=p['clearance']
d['Needle'].rotation_euler.z=math.radians(p['rest_angle'])
for pos,suffix in zip(p['rotors'],['Port','Starboard']):
 d=read('ember_turbine')
 c,root=group('06_Turbine_'+suffix,space@tr(pos)@Matrix.Rotation(math.pi/2,4,'X'))
 attach(d,c,root)
# 關閉未通電的引擎發光。
for o in body:
 for m in o.data.materials:
  if m and m.name.startswith(('熾熱','餘熱')):
   bs=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
   bs.inputs['Emission Strength'].default_value=0
   bs.inputs['Base Color'].default_value=(.04,.046,.055,1)
b.context.view_layer.update()
for o in list(sc.objects):
 if o.type=='EMPTY' and not o.children:b.data.objects.remove(o,do_unlink=True)
for col in list(b.data.collections):
 if not col.objects and not col.children:b.data.collections.remove(col)
b.ops.object.select_all(action='DESELECT')
for o in sc.objects:o.select_set(True)
b.context.view_layer.objects.active=body[0]
print('ASSEMBLY',len(sc.objects),space,flush=True)
assert all(o in body or o.name[:2].isdigit() for o in sc.objects)
for screen in b.data.screens:
 for area in screen.areas:
  if area.type=='VIEW_3D':
   v=area.spaces.active;v.overlay.show_overlays=False
   v.region_3d.view_location=(0,0,0);v.region_3d.view_distance=19
   v.region_3d.view_rotation=Vector((12,16,-11)).to_track_quat('-Z','Y')
   if screen.name=='Layout':v.shading.type='MATERIAL'
b.context.preferences.filepaths.save_version=0
b.ops.outliner.orphans_purge(do_recursive=True)
b.ops.wm.save_as_mainfile(filepath=str(out/'ember_prologue.blend'))
assert 'FINISHED' in b.ops.export_scene.gltf(filepath=str(out/'ember_prologue.glb'),export_format='GLB',export_animations=False,export_tangents=True)
