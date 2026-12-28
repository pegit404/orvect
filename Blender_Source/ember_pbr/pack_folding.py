from pathlib import Path
import json,struct,copy,sys
# 將 Blender 匯出的折疊版拆出三張大型貼圖，再補回飛行用尾焰。
root = Path(__file__).resolve().parents[2]
def read(p):
 with open(p,'rb') as f:
  f.seek(12);n=struct.unpack('<I',f.read(4))[0];f.read(4);g=json.loads(f.read(n));f.read(8);return g,f.read()
dest=Path(sys.argv[1])
dest.mkdir(parents=True, exist_ok=False)
g,data=read(root/'Blender_Source/ember_pbr/ember_folding.glb')
old,binary=read(root/'game/assets/models/ember/ember_flight.glb')
buf=bytearray()
for img in g['images']:
 v=g['bufferViews'][img['bufferView']]
 if img['name'] in ('albedo','normal','roughness'):
  name='ember_'+img['name']+'.png'
  assert img['mimeType']=='image/png'
  (dest/name).write_bytes(data[v['byteOffset']:v['byteOffset']+v['byteLength']])
  img['uri']=name;del img['bufferView']
  # 保留段落編號，避免其他貼圖與網格索引移位。
  v['byteLength']=4
for v in g['bufferViews']:
 start=v.get('byteOffset',0)
 v['byteOffset']=len(buf)
 buf+=data[start:start+v['byteLength']]
 buf+=bytes(-len(buf)%4)
def append(a):
 acc=copy.deepcopy(old['accessors'][a])
 v=copy.deepcopy(old['bufferViews'][acc['bufferView']])
 start=v.get('byteOffset',0)
 v['byteOffset']=len(buf)
 buf.extend(binary[start:start+v['byteLength']]);buf.extend(bytes(-len(buf)%4))
 acc['bufferView']=len(g['bufferViews']);g['bufferViews'].append(v)
 g['accessors'].append(acc)
 return len(g['accessors'])-1
for node in old['nodes']:
 if not node['name'].startswith('Exhaust_'):continue
 mesh=old['meshes'][node['mesh']]
 for p in mesh['primitives']:
  p['indices']=append(p['indices'])
  p['attributes']={k:append(a) for k,a in p['attributes'].items()}
  mat=old['materials'][p['material']]
  assert 'Texture' not in str(mat)
  p['material']=len(g['materials']);g['materials'].append(mat)
 node['mesh']=len(g['meshes']);g['meshes'].append(mesh)
 g['scenes'][0]['nodes'].append(len(g['nodes']));g['nodes'].append(node)
g['buffers'][0]['byteLength']=len(buf)
j=json.dumps(g,separators=(',',':')).encode()
j+=b' '*(-len(j)%4)
with (dest/'ember_folding.glb').open('wb') as f:
 f.write(struct.pack('<4sIII4s',b'glTF',2,28+len(j)+len(buf),len(j),b'JSON'));f.write(j);f.write(struct.pack('<I4s',len(buf),b'BIN\0'));f.write(buf)
print(dest/'ember_folding.glb')