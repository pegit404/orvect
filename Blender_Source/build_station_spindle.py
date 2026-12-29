"""Blender 背景模式製作原創六角站體，沿用飛行測試的六面柱輪廓。"""
import bpy
import math
import random
from pathlib import Path

base = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(218)
materials = []
def surface(name, color, metal, rough, power=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*color, 1)
    bs = mat.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*color, 1)
    bs.inputs["Metallic"].default_value = metal
    bs.inputs["Roughness"].default_value = rough
    if power:
        bs.inputs["Emission Color"].default_value = (*color, 1)
        bs.inputs["Emission Strength"].default_value = power
    materials.append(mat)

surface("Carbon", (.028,.041,.059), .85,.45)
surface("Titanium", (.3,.38,.46), .85,.36)
surface("Shield", (.55,.59,.63), .85,.39)
surface("Gunmetal", (.12,.16,.205), .85,.32)
surface("Service", (.68,.24,.043), .85,.38)
surface("Cabin", (.25,.68,1), .1,.3, 4.4)
surface("Amber", (1,.24,.028), .1,.27, 3.8)
surface("Beacon", (1,.145,.014), .1,.25, 5)
verts, faces, slots = [], [], []
def face(ids, material):
    faces.append(ids)
    slots.append(material)

def bridge(lo, hi, material):
    n = len(lo)
    for i in range(n):
        j = (i+1)%n
        face((lo[i],lo[j],hi[j],hi[i]),material)

# 高度一百、頂部半徑九，從頂往下收束至百分之八十二。
def taper(z):
    return .91+.0018*z

def ring(z,r):
    start=len(verts)
    for i in range(6):
        phi=math.pi*(i+.5)/3
        verts.append((math.cos(phi)*r*taper(z),math.sin(phi)*r*taper(z),z))
    return list(range(start,start+6))

last=None
for z,r,mat in [(-50,7.8,0),(-49.6,8.82,1),(-49,8.28,3),(48,8.28,0),(49,8.86,3),(50,7.9,2),(50,6.5,3),(49.6,6.1,1),(49.6,4.5,0),(49.9,4.3,1),(49.9,3.9,3),(49.5,3.6,0)]:
    row=ring(z,r)
    if last is None: face(row[::-1],0)
    else: bridge(last,row,mat)
    last=row
face(last,3)
def panel(x,z,width,height,depth,mat,cut=0,back=7.05):
    # 切角裝甲與燈窗，表面平行於收束的六角柱。
    w,h=width/2,height/2
    c=min(w*.8,h*.8,cut)
    outline=[(-w,-h),(w,-h),(w,h),(-w,h)] if not c else [
        (-w+c,-h),(w-c,-h),(w,-h+c),(w,h-c),(w-c,h),(-w+c,h),(-w,h-c),(-w,-h+c)]
    start=len(verts)
    for d in [back,depth]:
        for dx,dz in outline:
            y=x+dx
            verts.append(((co*d-si*y)*taper(z+dz),(si*d+co*y)*taper(z+dz),z+dz))
    n=len(outline)
    l=list(range(start,start+n))
    r=[i+n for i in l]
    face(l[::-1],0)
    bridge(l,r,3 if mat<5 else mat)
    face(r,mat)

for side in range(6):
    angle=side*math.pi/3
    co,si=math.cos(angle),math.sin(angle)
    # 縱向骨架及跨層加強帶。
    for x in [-4.05,4.05]:
        panel(x,0,.42,97,7.69,1,.13)
        for z in [-45,-19,15,44]:
            panel(x,z,.68,4.6,7.76,3,.2)
    for z in (-38,-9,23,43):
        panel(0,z,7.86,1.65,7.72,1,.22)
        panel(0,z+.29,7.78,.32,7.76,3)
    levels=[-48,-38,-24,-9,6,23,34,43,48]
    for i,(a,b) in enumerate(zip(levels,levels[1:])):
        mid=(a+b)/2
        height=b-a-2
        sign=1 if (i+side)%2 else -1
        panel(-1.32*sign,mid,4.86,height,7.48,rng.choice([1,1,2,3]),.53)
        panel(2.58*sign,mid,2.34,height,7.56,3,.35)
        panel(2.58*sign,mid,1.62,height*.82,7.65,rng.choice([1,3,3,0]),.2)
        # 副裝甲中央留一條縱向接縫，兩端加橫向鎖片。
        panel(2.58*sign,mid,.085,height*.81,7.674,0,0,7.60)
        for end in (-1,1):
            panel(2.58*sign,mid+height*.345*end,1.8,.17,7.70,1,0,7.53)
        if i in (1,4,6):
            panel(-1.34*sign,mid,4.27,height*.68,7.58,0,.25)
            for j in range(5):
                panel(-1.34*sign,mid+(j-2)*height*.115,3.94,.26,7.72,1,0,7.55)
        elif i in (2,5):
            panel(-2.87*sign,mid,.54,height*.93,7.56,4)
            for j in range(3):
                panel(-.64*sign,mid+(j-1)*1.46,2.94,.8,7.59,0)
                for k in range(4):
                    if rng.random()<.72:
                        panel(-.64*sign+(k-1.5)*.68,mid+(j-1)*1.46,.49,.49,7.69,5 if side%3 else 6,0,7.57)
        else:
            panel(-1.3*sign,mid,3.93,height*.78,7.55,0,.23)
            for row in [-1,1]:
                panel(-1.3*sign,mid+row*height*.197,3.74,height*.351,7.62,1,.15,7.5)
            panel(-1.3*sign,mid,2.78,.24,7.65,0)
        if (side+i)%3==1:
            panel(2.58*sign,mid,.41,min(height*.65,4),7.73,6,0,7.63)
    for z in [-38,-9,23,43]:
        panel(0,z-.28,6.6,.62,7.75,0)
        for i in range(8):
            if rng.random()<.69:
                panel((i-3.5)*.79,z-.28,.61,.55,7.79,5,0,7.73)
    # 切分立面檢修板，讓窄縫底下露出深色骨架。
    for z in (-31,-17,-2,14,29,39):
        for x in (-3.92,3.92):
            panel(x,z,.31,3.6,7.74,0,.07,7.64)
            panel(x,z,.11,3.18,7.77,5 if side%2 else 6,0,7.72)
    for z in [-48,48]:
        panel(0,z,1.28,1.46,7.7,0,.2)
        panel(0,z,1.0,1.0,7.79,7,.12,7.68)
mesh=bpy.data.meshes.new("Spindle")
mesh.from_pydata(verts,[],faces)
for mat in materials: mesh.materials.append(mat)
for f,index in zip(mesh.polygons,slots): f.material_index=index
mesh.update()
obj=bpy.data.objects.new("StationSpindle",mesh)
bpy.context.collection.objects.link(obj)
obj.select_set(True)
bpy.context.view_layer.objects.active=obj
# 各平面依其法線投影，避免拉絲在窄面上拉長。
uv=mesh.uv_layers.new(name="UVMap")
for poly in mesh.polygons:
    nx,ny,nz=poly.normal
    for index in poly.loop_indices:
        x,y,z=mesh.vertices[mesh.loops[index].vertex_index].co
        u,v=(x,y) if abs(nz)>.8 else (y*nx-x*ny,z)
        uv.data[index].uv=(u/7.5,v/7.5)
bevel=obj.modifiers.new("Armor edge bevel","BEVEL")
bevel.width=.024
bevel.segments=2
bevel.limit_method='ANGLE'
bevel.angle_limit=math.radians(28)
bevel.use_clamp_overlap=True
bevel.harden_normals=True
obj.modifiers.new("Weighted highlights","WEIGHTED_NORMAL")
obj.modifiers.new("Export triangles","TRIANGULATE").keep_custom_normals=True

def brushed(mat):
    tree=mat.node_tree
    bs=tree.nodes.get("Principled BSDF")
    bs.location=(640,150)
    tree.nodes.get("Material Output").location=(950,150)
    def node(kind,x,y):
        n=tree.nodes.new('ShaderNode'+kind)
        n.location=(x,y)
        return n
    wire=tree.links.new
    tex=node('TexCoord',-1520,220)
    # 鏡像平鋪，讓每張板上的拉絲首尾連續。
    tile=node('VectorMath',-1430,-80)
    tile.operation='FRACTION'
    wire(tex.outputs['UV'],tile.inputs[0])
    uvabs=node('VectorMath',-1230,220)
    uvabs.operation='SUBTRACT'
    uvabs.inputs[1].default_value=(.5,.5,0)
    wire(tile.outputs[0],uvabs.inputs[0])
    mirrored=node('VectorMath',-1080,220)
    mirrored.operation='ABSOLUTE'
    wire(uvabs.outputs[0],mirrored.inputs[0])
    def grain(y,scale,detail):
        stretch=node('VectorMath',-860,y)
        stretch.operation='MULTIPLY'
        stretch.inputs[1].default_value=scale
        wire(mirrored.outputs[0],stretch.inputs[0])
        noise=node('TexNoise',-630,y)
        wire(stretch.outputs[0],noise.inputs[0])
        noise.inputs['Scale'].default_value=1
        noise.inputs['Detail'].default_value=detail
        return noise.outputs[0]
    wide=grain(390,(6,9,1),5)
    lines=grain(35,(12,630,1),2)
    scratch=grain(-340,(65,920,1),1)
    cut=node('Math',-360,-350)
    cut.operation='GREATER_THAN'
    wire(scratch,cut.inputs[0])
    cut.inputs[1].default_value=.71
    mix=node('MixRGB',-340,200)
    mix.inputs[0].default_value=.52
    wire(wide,mix.inputs[1])
    wire(lines,mix.inputs[2])
    worn=node('Math',-110,180)
    worn.operation='MULTIPLY_ADD'
    wire(cut.outputs[0],worn.inputs[0])
    worn.inputs[1].default_value=-.24
    wire(mix.outputs[0],worn.inputs[2])
    ramp=node('ValToRGB',120,180)
    for e,pos,value in zip(ramp.color_ramp.elements,(.32,.68),(.30,.65)):
        e.position=pos
        e.color=(value,value,value,1)
    wire(worn.outputs[0],ramp.inputs[0])
    wire(ramp.outputs[0],bs.inputs['Roughness'])

for mat in materials[:5]:
    brushed(mat)
# 共用一張可平鋪的粗糙度圖；以標準 UV 平面烘焙，不把站體陰影混進材質。
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.samples=1
scene.render.bake.margin=0
scene.render.bake.use_clear=True
obj.select_set(False)
bpy.ops.mesh.primitive_plane_add(size=2,location=(30,0,0))
plane=bpy.context.object
bake_mat=materials[0].copy()
plane.data.materials.append(bake_mat)
image=bpy.data.images.new('spindle_roughness',width=2048,height=2048,alpha=False)
image.colorspace_settings.name='Non-Color'
target=bake_mat.node_tree.nodes.new('ShaderNodeTexImage')
target.image=image
bake_mat.node_tree.nodes.active=target
assert 'FINISHED' in bpy.ops.object.bake(type='ROUGHNESS')
# PNG 的 8 位元取樣上限取 165/255，確保輸出不超過 0.65。
import numpy as np
pixels=np.empty(len(image.pixels),dtype=np.float32)
image.pixels.foreach_get(pixels)
rgb=pixels.reshape(-1,4)[:,:3]
np.clip(rgb,77/255,165/255,out=rgb)
image.pixels.foreach_set(pixels)
image.update()
image.file_format='PNG'
image.pack()
bpy.data.objects.remove(plane,do_unlink=True)
bpy.data.materials.remove(bake_mat)
obj.select_set(True)
bpy.context.view_layer.objects.active=obj
# 保留可編輯的噪聲節點，貼圖另接在匯出用材質副本上。
for mat in materials[:5]:
    t=mat.node_tree
    n=t.nodes.new('ShaderNodeTexImage')
    n.location=(100,-300)
    n.image=image
    n.label="已烘焙的粗糙度"
bpy.context.preferences.filepaths.save_version=0
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        view=area.spaces.active
        view.region_3d.view_distance=108
        view.shading.type='MATERIAL'
        view.overlay.show_overlays=False
bpy.ops.wm.save_as_mainfile(filepath=str(base/'station_spindle_pbr.blend'))
for mat in materials[:5]:
    tree=mat.node_tree
    tex=next(n for n in tree.nodes if n.type=='TEX_IMAGE')
    tree.links.new(tex.outputs[0],tree.nodes.get('Principled BSDF').inputs['Roughness'])
dest=base.parent/'game/assets/models/station'
dest.mkdir(exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(dest/'station_spindle.glb'),export_format='GLB',export_apply=True,export_animations=False,export_tangents=False)
