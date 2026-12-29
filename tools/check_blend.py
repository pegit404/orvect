"""使用 Blender 背景模式檢查原稿及其外部檔案。"""
from pathlib import Path
import bpy

root = Path(__file__).resolve().parents[1]
files = sorted((root / "Blender_Source").rglob("*.blend"))
if not files:
    raise RuntimeError("找不到原稿")
for source in files:
    bpy.ops.wm.open_mainfile(filepath=str(source), load_ui=False, use_scripts=False)
    for ref in set(bpy.utils.blend_paths(absolute=False, packed=False)):
        if not ref:
            continue
        target = Path(bpy.path.abspath(ref)).resolve()
        if not ref.startswith("//") or not target.is_file() or not target.is_relative_to(root):
            raise RuntimeError(f"{source.name} 外部路徑異常 {ref}")
print(f"Blender PASS {len(files)}")
