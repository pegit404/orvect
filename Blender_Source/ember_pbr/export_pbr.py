import bpy as b, math,numpy as np
from mathutils import Matrix
from pathlib import Path
root=Path(__file__).resolve().parent
meshes=[o for o in b.context.scene.objects if o.type=='MESH']
assert len(meshes)==5
images={}
for name in ['albedo','roughness','normal']:
 img=b.data.images.load(str(root/(name+'.png')),check_existing=False)
 if name!='albedo':img.colorspace_settings.name='Non-Color'
 data=np.empty(len(img.pixels),dtype=np.float32)
 img.pixels.foreach_get(data)
 a=data.reshape(-1,4)[::23,:3]
 print(name,img.size[:],np.percentile(a[:,0],[10,50,90]),a.std(axis=0),flush=True)
 assert a.std(axis=0).max()>.001
 images[name]=img
 img.pack()
for m in {m for o in meshes for m in o.data.materials if m}:
 if m.name.startswith(('光學','艦籍','熾熱','餘熱')):continue
 t=m.node_tree
 for n in list(t.nodes):
  if n.type not in ('OUTPUT_MATERIAL','BSDF_PRINCIPLED'):t.nodes.remove(n)
 bs=next(n for n in t.nodes if n.type=='BSDF_PRINCIPLED')
 for i,(name,img) in enumerate(images.items()):
  tex=t.nodes.new('ShaderNodeTexImage');tex.image=img;tex.location=(-200,450-i*360)
  out=tex.outputs[0]
  if name=='normal':
   normal=t.nodes.new('ShaderNodeNormalMap');normal.location=(160,-300)
   t.links.new(out,normal.inputs['Color']);out=normal.outputs[0]
  t.links.new(out,bs.inputs[['Base Color','Roughness','Normal'][i]])
b.ops.object.select_all(action='DESELECT')
for o in meshes:
 o.data.transform(Matrix.Rotation(-math.pi/2,4,'Z'));o.data.update()
 b.context.view_layer.objects.active=o
 tri=o.modifiers.new('Triangles','TRIANGULATE')
 tri.quad_method='FIXED'
 tri.ngon_method='CLIP'
 tri.keep_custom_normals=True
 b.ops.object.modifier_apply(modifier=tri.name)
 o.select_set(True)
b.context.view_layer.objects.active=meshes[0]
b.context.preferences.filepaths.save_version=0
b.ops.file.make_paths_relative()
b.ops.wm.save_as_mainfile(filepath=str(root/'ember_baked.blend'))
assert 'FINISHED' in b.ops.export_scene.gltf(filepath=str(root/'ember_flight_pbr.glb'),export_format='GLB',use_selection=True,export_tangents=True,export_animations=False,export_image_format='AUTO')
