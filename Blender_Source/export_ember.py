import bpy as b, numpy as np, math
from pathlib import Path
from mathutils import Matrix
assert b.app.background and Path(b.data.filepath).stem=="ember_flight_edit"
root=Path(__file__).resolve().parent
out=root/'exports'/'ember_flight.glb'
sc=b.context.scene
groups=list(sc.collection.children)[:4]
assert [c.name[:2] for c in groups]==['01','02','03','04']
# 把舊化色階取樣到無縫貼圖，細微凹凸留在原始渲染檔。
rng=np.random.default_rng(42)
N=1024
def noise(k):
 a=rng.standard_normal((k,k)).astype('f')
 x=np.arange(N)*k/N
 i=x.astype(int);j=(i+1)%k
 t=(x-i).astype('f');t=t*t*(3-2*t)
 v=a[:,i]*(1-t)+a[:,j]*t
 return v[i,:]*(1-t[:,None])+v[j,:]*t[:,None]
field=sum(noise(12*2**i)*.72**i for i in range(7))
field=.5+field/field.std()*.083
texm=set()
for m in set(o.data.materials[0] for c in groups for o in c.objects if o.data.materials):
 tree=m.node_tree
 ramp=next((n for n in tree.nodes if n.type=='VALTORGB'),None)
 if not ramp:continue
 keys=list(ramp.color_ramp.elements)
 rgba=np.ones((N,N,4),dtype='f')
 for i in range(3):
  col=np.interp(field,[e.position for e in keys],[e.color[i] for e in keys])
  rgba[:,:,i]=np.where(col<=.0031308,col*12.92,1.055*col**(1/2.4)-.055)
 img=b.data.images.new('ember_'+str(len(texm)),N,N,alpha=False)
 img.pixels.foreach_set(rgba.ravel());img.update();img.pack()
 p=next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED')
 for n in list(tree.nodes):
  if n.type not in ('BSDF_PRINCIPLED','OUTPUT_MATERIAL'):tree.nodes.remove(n)
 tex=tree.nodes.new('ShaderNodeTexImage');tex.image=img
 tree.links.new(tex.outputs[0],p.inputs['Base Color']);texm.add(m)
# 依維修區域合併零件，保留獨立左右引擎。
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
 uv=me.uv_layers.new(name='UVMap')
 for f in me.polygons:
  axis=max(range(3),key=lambda k:abs(f.normal[k]))
  for idx in f.loop_indices:
   v=me.vertices[me.loops[idx].vertex_index].co
   uv.data[idx].uv=(v[(axis+1)%3]/3.6,v[(axis+2)%3]/3.6)
 me.transform(Matrix.Rotation(-math.pi/2,4,'Z'));me.update()
 meshes.append(o)
b.ops.object.select_all(action='DESELECT')
for o in meshes:o.select_set(True)
assert 'FINISHED' in b.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,export_cameras=False,export_lights=False,export_image_format='AUTO')
print('EXPORTED',len(meshes),len(texm),out.stat().st_size)

