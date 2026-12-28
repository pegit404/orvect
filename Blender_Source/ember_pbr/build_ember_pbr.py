import bpy as b, math, time
from pathlib import Path
from mathutils import Matrix
root=Path(__file__).resolve().parent
sc=b.context.scene
groups=list(sc.collection.children)[:4]
obs=[o for c in groups for o in c.objects]
assert len(obs)==1628
def log(*a):print(*a,flush=True)
for o in obs:
 mod=next((m for m in o.modifiers if m.type=='BEVEL'),None)
 if not mod:
  mod=o.modifiers.new('Edge','BEVEL')
  mod.width=min(.008,max(o.dimensions)*.007)
  mod.limit_method='ANGLE'
 mod.segments=max(2,min(3,mod.segments))
 mod.use_clamp_overlap=True
mats={o.active_material for o in obs if not o.active_material.name.startswith(('光學','艦籍','熾熱','餘熱'))}
for m in mats:
 t=m.node_tree
 def node(kind,x,y):
  n=t.nodes.new('ShaderNode'+kind);n.location=(x,y);return n
 def link(out,inp):t.links.new(out,inp)
 bs=next(n for n in t.nodes if n.type=='BSDF_PRINCIPLED')
 bs.location=(600,100)
 next(n for n in t.nodes if n.type=='OUTPUT_MATERIAL').location=(920,100)
 geo=node('NewGeometry',-1500,-450)
 noi=node('TexNoise',-1150,-450);noi.inputs['Scale'].default_value=3.8
 link(geo.outputs['Position'],noi.inputs[0])
 ramp=node('ValToRGB',-840,-430)
 for e,x,v in zip(ramp.color_ramp.elements,[.30,.70],[.25,.75]):
  e.position=x;e.color=(v,v,v,1)
 link(noi.outputs[0],ramp.inputs[0]);link(ramp.outputs[0],bs.inputs['Roughness'])
 ao=node('AmbientOcclusion',-830,480);ao.samples=6;ao.inputs['Distance'].default_value=.23
 dirt=node('MixRGB',-420,460);dirt.blend_type='MULTIPLY';dirt.inputs[0].default_value=.56
 base=bs.inputs['Base Color']
 if base.is_linked:link(base.links[0].from_socket,dirt.inputs[1])
 else:dirt.inputs[1].default_value=base.default_value
 link(ao.outputs[0],dirt.inputs[2])
 stretch=node('VectorMath',-1200,-900);stretch.operation='MULTIPLY';stretch.inputs[1].default_value=(2,95,68)
 link(geo.outputs['Position'],stretch.inputs[0])
 scratch=node('TexNoise',-970,-900);scratch.inputs['Scale'].default_value=1
 link(stretch.outputs[0],scratch.inputs[0])
 mask=node('ValToRGB',-710,-890);mask.color_ramp.elements[0].position=.62;mask.color_ramp.elements[1].position=.76
 link(scratch.outputs[0],mask.inputs[0])
 edge=node('MapRange',-380,-740);edge.inputs[1].default_value=.49;edge.inputs[2].default_value=.59;edge.inputs[3].default_value=.045;edge.inputs[4].default_value=.53
 link(geo.outputs['Pointiness'],edge.inputs[0])
 mul=node('Math',-110,-480);mul.operation='MULTIPLY';link(mask.outputs[0],mul.inputs[0]);link(edge.outputs[0],mul.inputs[1])
 worn=node('MixRGB',200,440);link(mul.outputs[0],worn.inputs[0]);link(dirt.outputs[0],worn.inputs[1]);worn.inputs[2].default_value=(.53,.56,.59,1);link(worn.outputs[0],base)
 bump=node('Bump',220,-420);bump.inputs['Strength'].default_value=.28;bump.inputs['Distance'].default_value=.012;bump.invert=True
 if bs.inputs['Normal'].is_linked:link(bs.inputs['Normal'].links[0].from_socket,bump.inputs['Normal'])
 link(mask.outputs[0],bump.inputs['Height']);link(bump.outputs[0],bs.inputs['Normal'])
sc.render.engine='CYCLES'
b.ops.wm.save_as_mainfile(filepath=str(root/'ember_procedural.blend'),copy=True)
log('source saved')
parts=[]
for c,name in zip(groups,['Hull','Wings','Dorsal','Engine']):
 objs=list(c.objects)
 if name=='Engine':
  for sign,side in [(-1,'Port'),(1,'Starboard')]:
   parts.append((name+side,[o for o in objs if (o.matrix_world @ o.data.vertices[0].co).y*sign>0]))
 else:parts.append((name,objs))
assert sum(len(a) for _,a in parts)==1628
meshes=[]
for name,objs in parts:
 b.ops.object.select_all(action='DESELECT')
 for o in objs:o.select_set(True)
 b.context.view_layer.objects.active=objs[0]
 b.ops.object.convert(target='MESH')
 b.ops.object.join()
 o=b.context.object;o.name='Ember'+name
 b.ops.object.transform_apply(location=True,rotation=True,scale=True)
 me=o.data;me.update()
 meshes.append(o)
for o in list(sc.objects):
 if o not in meshes:b.data.objects.remove(o,do_unlink=True)
for o in meshes:o.select_set(True)
log('uv',sum(len(o.data.polygons) for o in meshes))
b.ops.object.mode_set(mode='EDIT')
b.ops.mesh.select_all(action='SELECT')
b.ops.uv.smart_project(angle_limit=math.radians(72),island_margin=.001,margin_method='ADD',area_weight=.7)
b.ops.object.mode_set(mode='OBJECT')
log('uv done')
sc.cycles.samples=1
sc.render.bake.margin=4
sc.render.bake.margin_type='EXTEND'
sc.render.bake.use_clear=False
sc.render.bake.use_selected_to_active=False
sc.render.bake.target='IMAGE_TEXTURES'
N=4096
images={}
allm={m for o in meshes for m in o.data.materials if m}
for channel in ['Albedo','Roughness','Normal']:
 img=b.data.images.new('Ember_'+channel,N,N,alpha=False)
 images[channel]=img
 if channel!='Albedo':img.colorspace_settings.name='Non-Color'
 for m in allm:
  t=m.node_tree
  n=t.nodes.new('ShaderNodeTexImage');n.image=img;t.nodes.active=n
  if channel=='Albedo':
   bs=next(n for n in t.nodes if n.type=='BSDF_PRINCIPLED')
   out=next(n for n in t.nodes if n.type=='OUTPUT_MATERIAL')
   e=t.nodes.new('ShaderNodeEmission');v=bs.inputs['Base Color']
   if v.is_linked:t.links.new(v.links[0].from_socket,e.inputs[0])
   else:e.inputs[0].default_value=v.default_value
   t.links.new(e.outputs[0],out.inputs[0])
 log('bake',channel)
 assert 'FINISHED' in b.ops.object.bake(type={'Albedo':'EMIT','Roughness':'ROUGHNESS','Normal':'NORMAL'}[channel])
 img.filepath_raw=str(root/(channel.lower()+'.png'));img.file_format='PNG';img.save()
 for m in allm:
  t=m.node_tree
  if channel=='Albedo':
   bs=next(n for n in t.nodes if n.type=='BSDF_PRINCIPLED')
   out=next(n for n in t.nodes if n.type=='OUTPUT_MATERIAL')
   t.links.new(bs.outputs[0],out.inputs[0])
  for n in list(t.nodes):
   if n.type in ('EMISSION','TEX_IMAGE'):t.nodes.remove(n)
 log('saved',channel)
b.ops.wm.save_as_mainfile(filepath=str(root/'stage.blend'))