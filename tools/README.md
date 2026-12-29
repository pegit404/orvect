# ORVECT 開發工具與素材流程

在 VS Code 開啟整個 `orvect` 資料夾。用 Godot 4.8 開啟 [game/project.godot](../game/project.godot)。依 [GDD 09 的 H15-C](../docs/ORVECT-GDD-09.md)，目前先做手機帳號、任務和燃料同步，再接 PC 機庫與飛行。手機 3D 戰鬥後置。

| 階段 | 工具與操作 | 驗收方式 |
| --- | --- | --- |
| 任務與同步 | 在 VS Code 查看 [A1.3 原型](../prototypes/orvect-a1.3.html)，用 Godot 製作正式介面。新圖示可用 Krita 或 GIMP 畫好，輸出 PNG 到 `game/assets/textures/` | 綁定帳號後依序取得 50、25、25 燃料。重送或再加 10，手機與 PC 都應顯示 100。這是待驗收目標 |
| 機庫與飛行 | 用 Blender 編輯原創模型，先在 Godot 獨立場景檢查比例、艦首方向、貼圖與光照 | 開啟 [機庫場景](../game/scenes/levels/hangar.tscn)，確認模型引用與預期一致 |
| 聲音 | 用 Audacity 剪輯自錄音效，輸出 WAV 或 OGG 到 `game/assets/audio/`。需要合成提示音時可用 Bfxr，原創配樂可用 LMMS | 在遊戲內確認音量、循環接點與選單靜音 |

## 在 Godot 測試任務燃料

這是單機模擬，手機與 PC 面板共用測試資料。真機 QR 綁定與網路同步仍需另外驗收。

1. 在 Godot 左下角「檔案系統」展開 `res://tests/`，雙擊 [mock_task_sync.tscn](../game/tests/mock_task_sync.tscn)，按 F6 執行目前場景。
2. 點「綁定同一測試帳號」，在手機面板點「專注學習」。兩邊應顯示 50 / 100 燃料。
3. 在 PC 面板重送同一任務，確認顯示「未重複發放」，兩邊仍為 50。
4. 在 PC 點「閱讀」，再到手機點「散步」。兩邊應依序升到 75、100。
5. 點「整理計畫」，確認任務已完成，兩邊仍為 100。按 F8 結束。

## 在 VS Code 比對模型

點「終端機 → 新增終端機」，在專案根目錄的 PowerShell 執行以下指令。

```powershell
python -X utf8 tools/check_models.py
```

檢查只讀取檔案。它以 `Blender_Source/exports/` 的 GLB 為基準，逐一比對三個指定目錄第一層的同名檔案。括號表示機庫場景直接引用該路徑。內容不同無法判斷哪份較新，也可能只是匯出設定不同。

整合版請先看[換電腦指南](../SETUP.md)與[折疊艦製作步驟](../Blender_Source/ember_pbr/README.md)。以下是舊版對照紀錄。

在 `development/desktop-wip` 的 `f26372a` 版本，預期看到以下結果。

| 模型 | 檢查結果與下一步 |
| --- | --- |
| Vesper_Lift.glb | 四份內容相同。機庫正在使用。更新時一起核對兩個展示專案 |
| Dock.glb | 主遊戲與序章預覽相同，兩者均與 Blender 匯出檔不同。先在 Godot 比對外觀、尺寸與停靠位置，保留各版本 |
| ember_flight.glb | 主遊戲模型根目錄沒有同名檔。另一分支 `development/ember-vfx-v1` 已有 `game/assets/models/ember/`，整合前先檢查該分支，避免重複匯入 |

## 修改餘燼號

1. 在 Blender 開啟 [ember_flight_edit.blend](../Blender_Source/ember_flight_edit.blend)，先另存工作副本。調整模型後，在「UV Editing」檢查貼圖是否拉伸。
2. 預覽時從「檔案 → 匯出 → glTF 2.0」選 GLB，另取檔名。正式輸出前查看 [export_ember.py](../Blender_Source/export_ember.py)。腳本要求背景模式、原始檔名與前四組集合順序，會處理材質並寫回固定的匯出路徑。手動匯出可能呈現不同效果。
3. 確認目標分支後，將候選 GLB 用新檔名放進主專案的模型資料夾。等 Godot 匯入完成，把模型拖到空白 3D 場景檢查。確認後再更換正式場景引用，展示專案只同步需要展示的版本。
4. 在 VS Code「原始檔控制」核對模型、貼圖和 Godot 產生的 `.import`。只提交這次需要的檔案。大型二進位檔反覆更新時再評估 Git LFS，先確認協作者環境與儲存額度。

## 外部素材登記

維持原創角色、星艦與介面。若需測試環境光或材質，可先查看 Poly Haven。Kenney 僅作原型候選。Freesound、OpenGameArt 和 Pixabay 的項目要逐件核對授權。下載前確認用途符合專案規則，匯入前在下表新增紀錄並保存授權證明。來源或使用條件不明時先保留在專案外。

| 專案檔案路徑 | 作者與作品名 | 單項來源網址 | 授權名稱、版本與證明位置 | 署名、修改與散布條件 | 核對日期與用途 |
| --- | --- | --- | --- | --- | --- |
