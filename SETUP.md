# ORVECT 換電腦指南

## 下載與開啟

在 Windows 安裝 Git for Windows（含 Git LFS）、Godot 4.8 標準版與 VS Code。編輯原稿或執行完整檢查另需 Blender 5.3。請使用有儲存庫權限的 GitHub 帳號。第一次下載包含模型與影片，建議預留數 GB 空間。

在 VS Code 點「終端機 → 新增終端機」，選 PowerShell，切到要存放專案的上層目錄。以下指令會建立新資料夾，請避開已有的工作目錄。

```powershell
git lfs install
git clone --branch development/portable-integration --single-branch https://github.com/pegit404/orvect.git orvect_portable
cd orvect_portable
git lfs pull
git lfs fsck
git status -sb
```

看到「Git LFS fsck OK」及分支名稱 development/portable-integration 代表已取得大型檔案並切到整合版。若模型只有幾百位元組，先確認 Git LFS 已安裝及帳號有權限，再重新執行 git lfs pull。下載網頁上的 ZIP 可能只拿到大型檔案的指標。

在 VS Code 點「檔案 → 開啟資料夾」，選 orvect_portable。Godot 專案管理員點「匯入」，依需要選以下檔案，等首次匯入完成再按 F5。

| 檔案 | 預期畫面 |
| --- | --- |
| game/project.godot | 主遊戲選單。點「進入飛行測試」查看餘燼號 |
| fleet/project.godot | 星艦展示庫 |
| ORVECT_Preview/project.godot | 序章預覽 |

主遊戲左下「檔案系統」雙擊 scenes/levels/hangar.tscn，再按 F6 查看機庫。雙擊 tests/mock_task_sync.tscn 按 F6 可查看兩個面板的任務完成數及燃料，這是單機模擬。瀏覽器可直接開啟 prototypes 下四個 HTML 原型與 docs/orvect-plan.html。

## 英文語音

本機的玩家存檔、音量設定及語音快取不隨 Git 移轉。安裝 Microsoft Zira Desktop 英文語音後，在專案根目錄執行以下指令。這會重建目前使用者的語音，保留存檔。未安裝時仍可透過中文字幕遊玩。

```powershell
powershell.exe -NoProfile -File .\build_voice_cache.ps1
```

## 驗證

把以下兩個路徑換成本機實際的執行檔。若程式已加到 PATH，可直接執行 powershell.exe -NoProfile -File .\tools\verify_portable.ps1。加上 -Voice 可一併測試 Zira。驗證在 Windows 暫存目錄建立獨立使用者資料，Godot 也會在各專案重新建立匯入快取。

```powershell
powershell.exe -NoProfile -File .\tools\verify_portable.ps1 -Godot "C:\Tools\Godot_v4.8-stable_win64_console.exe" -Blender "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -Voice
```

看到 ORVECT PASS 代表 Git LFS、Blender 外部路徑、三個 Godot 專案匯入與啟動、11 組自動測試都通過。視覺效果、實機效能和音色仍需在目標電腦確認。

## 製作檔與備份

- 遊戲執行素材在 game/assets。Godot 會從 GLB 自動解出部分貼圖，請保留現有忽略規則。
- [折疊艦製作步驟](Blender_Source/ember_pbr/README.md)涵蓋原稿、貼圖及輸出。修改前先另存副本。舊版建模腳本 build_ember_flight.py 需要 Windows 微軟正黑體粗體。
- archive/screenshots 放截圖，archive/videos 放影片，archive/notes 放歷史交接紀錄。舊文件中的路徑僅供回溯。
- 現行機庫保留折疊與維修流程，無底色貼圖的甲板可使用舊材質。archive/hangar_d47681d/hangar.patch 記錄舊機庫調整。若需重現，在獨立的 d47681d 工作目錄套用該補丁，從整合版複製 game/assets/shaders 下 hangar_deck、hangar_vignette 及 game/assets/textures 下 hangar_normal、hangar_roughness 的檔案和對應匯入資訊。不要將舊補丁套在現行機庫。
- 換機前先確認 git status -sb，提交後推送自己的 development/ 分支。另一台電腦切到相同分支後執行 git pull --ff-only 與 git lfs pull。
