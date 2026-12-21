from pathlib import Path
import bpy, sys
root = Path(__file__).resolve().parent
names = ("Dock",)
if "--" in sys.argv:
    source = Path(bpy.data.filepath)
    assert source.parent == root and source.stem in names
    out = root / "exports"
    out.mkdir(exist_ok=True)
    target = out / (source.stem + ".glb")
    assert "FINISHED" in bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB")
    print("Exported", target)
else:
    for name in names:
        target = root / (name + ".blend")
        if target.exists():
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        path = root.parent / "ORVECT_Preview" / (name + ".glb")
        assert "FINISHED" in bpy.ops.import_scene.gltf(filepath=str(path))
        meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        assert meshes
        print(name, "meshes", len(meshes))
        for img in bpy.data.images:
            if img.source == "FILE" and not img.packed_file:
                img.pack()
        bpy.ops.object.select_all(action="DESELECT")
        for area in bpy.context.screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.overlay.show_overlays = False
                area.spaces.active.shading.color_type = "MATERIAL"
                region = next(r for r in area.regions if r.type == "WINDOW")
                with bpy.context.temp_override(area=area, region=region):
                    bpy.ops.view3d.view_all(center=False)
        bpy.ops.wm.save_as_mainfile(filepath=str(target))
