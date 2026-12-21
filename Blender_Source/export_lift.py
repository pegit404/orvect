import bpy as b
from pathlib import Path
root=Path(__file__).resolve().parent
assert Path(b.data.filepath).stem=="Vesper_Lift"
b.ops.object.select_all(action="DESELECT")
for o in b.context.scene.objects:
    if o.type in {"MESH","CURVE"} and not o.name.startswith("Jet"):
        o.select_set(True)
        b.context.view_layer.objects.active=o
for m in b.data.materials:
    if m.node_tree:
        for n in list(m.node_tree.nodes):
            if n.type not in {"BSDF_PRINCIPLED","OUTPUT_MATERIAL"}:
                m.node_tree.nodes.remove(n)
b.ops.object.convert(target="MESH")
b.ops.object.join()
o=b.context.object
o.name="VesperLiftHull"
b.ops.object.origin_set(type="ORIGIN_GEOMETRY",center="BOUNDS")
o.location=(0,0,0)
print(o.dimensions[:])
assert "FINISHED" in b.ops.export_scene.gltf(filepath=str(root/"exports/Vesper_Lift.glb"),export_format="GLB",use_selection=True)
