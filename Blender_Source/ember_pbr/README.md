# 餘燼號折疊版

在 Blender 5.3 開啟 `ember_folding.blend`。第 1 格收納，第 65 格展開，第 96 格開始折回，第 160 格回到收納狀態。雙砲和渦輪保持外露，左舷保留 EMBER。

## 在 Godot 4.8 查看

以 `game/project.godot` 開啟主專案。雙擊 `res://scenes/levels/hangar.tscn` 再按 F6，點「收納艦面」或「展開艦面」。展開後可繼續序章維修。飛行場景 `res://scenes/levels/flight_test.tscn` 固定使用收納姿態。

機庫沿用原本的吊架、左翼拆板與維修動畫。飛行場景使用新版艦體及原本的雙引擎尾焰。遊戲模型和三張外部 4K 貼圖必須放在同一個 `game/assets/models/ember/folding/` 資料夾。Godot 會從模型自動產生其餘小型貼圖。

## 更新模型

1. 在 Blender 匯出 `ember_folding.glb` 到這份文件旁。保留物件名稱和場景名 DeckFold，套用修改器，輸出切線，將整個場景合成一段動畫。可以參考 `build_folding.py` 最後一行的匯出設定。
2. 在儲存庫根目錄執行 `python Blender_Source/ember_pbr/pack_folding.py build/folding`。輸出資料夾須尚未建立，工具會讀取舊飛行模型的 Exhaust_Port 與 Exhaust_Starboard。
3. 確認輸出包含 GLB 與三張 PNG，再一起更新到遊戲的 folding 目錄，保留原有的 .import 檔。重新匯入後執行序章與飛行測試。

## 從原稿重建

先備份手動調整過的檔案，腳本會寫入固定檔名。依序使用 Blender 背景模式載入左欄檔案，並用 --python 執行同資料夾內的腳本。

| 輸入 | 腳本 | 產出 |
| --- | --- | --- |
| ember_flight_edit.blend | build_ember_pbr.py | 程序材質、三張貼圖與 stage.blend |
| stage.blend | export_pbr.py | ember_baked.blend |
| ember_baked.blend | build_prologue.py | ember_prologue.blend |
| ember_prologue.blend | build_folding.py | ember_folding.blend 和內嵌貼圖的 GLB |

整合版使用 Git LFS 保存完整內嵌 GLB、原稿與影片。截圖和影片分別放在 archive/screenshots、archive/videos。請參閱[換電腦指南](../../SETUP.md)。