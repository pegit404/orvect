"""在 Blender 背景模式產生 20 公尺格的迷宮零件，僅清空工廠新場景。"""
import bpy
import bmesh
import math
from pathlib import Path
from mathutils import Matrix, Vector

root = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)


def metal(name, color, energy=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    inputs["Base Color"].default_value = (*color, 1)
    inputs["Metallic"].default_value = 0.85
    inputs["Roughness"].default_value = 0.45
    if energy:
        inputs["Emission Color"].default_value = (*color, 1)
        inputs["Emission Strength"].default_value = energy
    return mat


materials = [
    metal("Hull", (.18,.21,.25)), metal("Graphite", (.046,.06,.085)),
    metal("Titanium", (.36,.41,.49)), metal("Copper", (.53,.19,.045)),
    metal("Guide", (.02,.64,1), 4), metal("Beacon", (1,.19,.012), 4),
    metal("Window", (.58,.76,1), 2)
]


def box(x, y, z, w, d, h, mat, angle=0):
    transform = Matrix.Translation(Vector((x,y,z))) @ Matrix.Rotation(angle,4,'Y') @ Matrix.Diagonal((w,d,h,1))
    verts = bmesh.ops.create_cube(bm, size=1, matrix=transform)["verts"]
    for v in verts:
        for face in v.link_faces:
            face.material_index = mat


def finish(name):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for mat in materials:
        mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bevel = obj.modifiers.new("Bevel", "BEVEL")
    bevel.width = .045
    bevel.segments = 2
    bevel.harden_normals = True


bm = bmesh.new()
box(0,0,0,19.98,1.12,19.98,1)
for s in [-1,1]:
    for x in [-6,0,6]:
        for z in [-5,5]:
            box(x,s*.62,z,5.86,.26,9.76,0)
            box(x,s*.76,z,5.26,.12,8.94,2 if x==0 else 0)
            for k in range(4):
                box(x,s*.855,z+3.45-k*.32,3.7,.10,.16,1)
            box(x,s*.85,z-3.8,3,.08,.14,3)
    for x in [-9.3,9.3]:
        box(x,s*.73,0,.55,.36,19.92,2)
        for z in [-8,-4,0,4,8]:
            box(x,s*.92,z,.87,.16,.54,1)
            box(x,s*1.01,z,.44,.05,.12,6)
    for x in [-3,3]:
        box(x,s*.80,0,.22,.28,19.9,3)
finish("HullWall")

bm = bmesh.new()
for x in range(-9,10,3):
    box(x,0,0,.48,1.4,20,2)
for z in [-9.5,0,9.5]:
    box(0,0,z,20,1.6,.8,0)
for x in [-7.5,-4.5,-1.5,1.5,4.5,7.5]:
    for s in [-1,1]:
        box(x,0,s*4.75,.34,1,9.72,1,s*.29)
for z in range(-9,10):
    box(0,0,z,20,.3,.16,0)
finish("SkyTruss")

bm = bmesh.new()
for s in [-1,1]:
    box(s*8.55,0,0,.9,1.6,18,1)
    box(0,0,s*8.55,16.2,1.6,.9,1)
    for t in [-1,1]:
        for u in [-5.7,0,5.7]:
            box(s*8.55,t*.81,u,.68,.18,5.36,2)
            box(u,t*.81,s*8.55,5.36,.18,.68,2)
            box(s*8.49,t*.93,u,.27,.12,4.92,4)
            box(u,t*.93,s*8.49,4.92,.12,.27,4)
    box(s*8.08,0,0,.09,1,15.7,4)
    box(0,0,s*8.08,15.7,1,.09,4)
finish("GateFrame")

bm = bmesh.new()
box(0,0,0,3,1.2,15,1)
for x in [-1.2,0,1.2]:
    box(x,0,0,.78,1.48,13,5)
for z in [-7,-4,0,4,7]:
    box(0,0,z,3.6,1.72,.65,2)
    box(0,0,z,3.8,1.78,.21,3)
finish("ReactorPillar")
bpy.ops.wm.save_as_mainfile(filepath=str(root/"Blender_Source/maze_kit.blend"))
bpy.ops.export_scene.gltf(filepath=str(root/"game/assets/models/station/maze_kit.glb"), export_format="GLB", export_apply=True)
