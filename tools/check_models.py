"""唯讀比對 Blender 匯出模型及主遊戲、展示專案中的同名檔案。"""

from hashlib import file_digest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def digest(path: Path) -> bytes:
    with path.open("rb") as stream:
        return file_digest(stream, "sha256").digest()


def main() -> None:
    scene = (ROOT / "game/scenes/levels/hangar.tscn").read_text(encoding="utf-8")
    models = sorted((ROOT / "Blender_Source/exports").glob("*.glb"))
    if not models:
        raise SystemExit("找不到 Blender 匯出的 GLB，請確認目前分支。")
    for model in models:
        source = digest(model)
        for folder in ("game/assets/models", "fleet/models", "ORVECT_Preview"):
            path = ROOT / folder / model.name
            if path.is_file():
                state = "相同" if digest(path) == source else "內容不同"
            elif folder == "game/assets/models":
                state = "根目錄無同名檔"
            else:
                continue
            if folder == "game/assets/models" and f'path="res://assets/models/{model.name}"' in scene:
                state += "（機庫直接引用）"
            print(f"{folder}/{model.name}  {state}")


if __name__ == "__main__":
    main()
