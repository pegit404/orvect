# ORVECT 工作交接

更新：2026-12-23｜分支：`development/ember-vfx-v1`｜左翼修復版本：`c78d3c2`

這份文件給接手的 Claude Code、Codex 或開發者。開發規則見 [AGENTS.md](AGENTS.md)，專案操作見 [game/README.md](game/README.md)。

## 先看這裡（2026-12-23）

遊戲主專案是 `game/`（Godot 4.8、GDScript、Forward+）。目前可以：在起始畫面管理今日任務、累積燃料與維修材料並自動存檔；進入序章機庫喚醒 AI 核心、用材料修復四個系統；進入飛行測試場。還沒有帳號、雲端同步與戰鬥。

**場 03 已完成左翼電路艙與換板演出。** 主電纜接入艙壁，提板時能看見接頭閃光。飛行測試已套用尾焰 v1.1。

[維修動畫](archive/videos/Blender_Source/wing_repair_preview.mp4) · [Godot 拆板畫面](archive/screenshots/Blender_Source/wing_repair_open.png) · [Blender 電路艙](archive/screenshots/Blender_Source/wing_circuit_bay.png)

### 已完成

| 項目 | 內容 | 位置 |
|---|---|---|
| 維修材料 | 完成任務依大小取得 1／2／5 份，每日上限 10；船體 6、反應爐與引擎 10、導航與雷達 7、武器 7，共 30 份。使用者同意，標暫定 | `game/data/prologue.json`、`scripts/core/prologue_rules.gd`、`scripts/autoload/game_state.gd` |
| 機庫顏色修正 | `hangar_07.glb` 有四個材質（Oil stained concrete、Brushed deck、Chipped lacquer、Oxidized wall）把顏色貼圖誤接到法線貼圖，地板與牆面變成黃綠色。已直接修正 GLB，使用者截圖確認正常 | `game/assets/models/ember/hangar_07.glb` |
| 船體修復演出 | 鏡頭到左翼，機械臂取下 EMBER 舊外板、換上新板、焊接三次，工作燈掃過後回全景。可跳過；修復結果在演出前就存檔。開發版有「重播」按鈕 | `scripts/levels/hull_repair.gd`（流程）、`wing_plate.gd`（從 `EmberWings` 拆出外板）、`scripts/core/arm_solver.gd`（機械臂關節） |
| 分幕劇情 | 19 場，依使用者的過場稿寫成 | `docs/ORVECT-scenes.md` |

演出的時間、位置與字幕都在 `game/data/prologue.json` 的 `hull_repair`，調整節奏改那裡即可。

### 重新匯出 `hangar_07.glb` 前必看

- Blender 來源不在儲存庫。**先在 Blender 斷開上述四個材質接到 Normal 的顏色貼圖**（或改接真正的法線貼圖），否則黃綠色會回來。
- 保留節點名稱 `EmberWings`、`Arm1_*`、`Inspection_1`、`Contact_1`，以及動畫 `CoreLift`、`ServiceSweep`。
- EMBER 外板外形若有變，要更新 `hull_repair.plate`。

### 測試狀態（使用者電腦，Godot 4.8 實際執行）

- 版本 `1dc1430`：`test_prologue.tscn` 通過，玩家存檔沒有變動。
- 版本 `dc50a2f`：`test_save.tscn`、`test_main_menu.tscn`、`test_flight.tscn` 通過；之後的版本沒有重跑這三組。
- 尾焰 v1.1 與左翼電路艙整合後，已通過 AGENTS.md 所列八組測試。

### 已確認的劇情設定（不要改）

- 星艦是餘燼號 Ember；AI 原名留守者 Warden，第四幕才揭曉。ORVECT＝Origin Return Vector，網道＝Origin。
- 大失聯約在 100 年前；AI 核心在月球背面被發現。
- 三個結局。起源探索者需第一幕三件道具且必含深空共鳴核心，補回道具計入。守護者結局由艦長親手鬆開核心。
- 場 16 只說訊號底下是一段求救，不揭曉是誰發出的。
- 場 18 使用目前的版本；文件裡標示「時間線版本」的那段影像，要等謎底定案後才使用。
- 喚醒 AI 時，三句系統播報只有字幕，只有「艦長，歡迎回來。」會配音。

### 接下來的候選工作（由使用者決定順序）

1. 依使用者試看結果調整船體演出。
2. 夾取、焊接音效，以及「艦長，歡迎回來。」配音。
3. 其餘三個系統的修復演出：場 04 反應爐與引擎、場 05 導航與雷達、場 06 武器。
4. 是否把這個分支合併回 `development/integration`（目前落後，使用者尚未決定）。
5. GDD 09 的主線：手機任務工具與 PC 同步，見下方「下一步」。

### 和使用者合作

使用者沒有寫程式經驗。回覆用繁體中文、避免術語，操作步驟寫出要點哪裡、看到什麼算成功。改完就請使用者試看並截圖，畫面問題靠截圖才抓得到。

## 2026-12-22：GDD 09 帶來的變化

使用者提供的 [GDD 第 09 階段](docs/ORVECT-GDD-09.md) 已寫入 `docs/`、`AGENTS.md` 與 `01`、`06`、`07` 規劃資料夾。和舊文件不一致時以 GDD 09 為準；標「提案」的內容可估工測試，仍待確認。

- **開發順序反轉**：手機任務工具優先（帳號、任務、燃料同步），再做 PC 第七維修機庫與飛行。交付順序見 `docs/ORVECT-design.md` 第 7 節。
- **飛行輔助獎勵**：輔助越少，額外百分比獎勵越高，全手動另有成就（取代「只給成就」）。
- **航程**：正式航程 18,000 燃料，最快 180 天，22 關。第一幕六個航點燃料不變。
- **名稱**：星艦「餘燼號」、AI 真名「留守者 Warden」（第四幕揭露）、ORVECT = Origin Return Vector。
- **結局**：起源探索者需第一幕三件不同道具且必含深空共鳴核心，補回道具計入。
- **養成**：材料保證強化成功、另累積實戰經驗；戰敗收少量信用點維修。

程式現有數值（10／25／50 燃料、每日 100、啟航 100、六個航點門檻）都和 GDD 09 一致，這次沒有改程式。

## 接手步驟

1. 切到 `integration/ember-hangar-v0.2` 並拉取最新版本。`development/integration` 目前落後；`development/godot-project` 是合併前的內容，不要接續。
2. 用 Godot 4.8 匯入 `game/project.godot`。第一次先執行 `godot --headless --path game --import`。
3. 執行 `AGENTS.md` 列出的測試，確認起點正常。
4. 不要直接推送到 `main`。儲存庫是**公開**的，提交前檢查有無個人路徑或私人資料。

## 已完成

| 項目 | 內容 | 主要位置 |
|---|---|---|
| 專案整合 | Claude Code、Codex 與 GitHub 三邊成果合為一個專案，`graybox/` 已移除 | `game/` |
| 飛行 | 六方向推進、滾轉、三級輔助、衝刺能量、遠近視角、自由環視 | `game/scripts/ships/`、`scripts/core/flight_model.gd` |
| 碰撞與耐久 | 高速撞擊扣耐久，歸零後重置 | `game/scripts/ships/player_ship.gd` |
| 物件互動 | 準星吸附；F 綁定，再按 F 放下貨櫃或收納文明殘片 | `game/scripts/ships/interactor.gd` |
| 美術風格 | 失落文明 × 寫實工業科幻：程式化材質、遺跡、桁架、星空 | `game/assets/` |
| 介面 | 飛行 HUD、起始畫面、共用主題 | `game/scenes/ui/`、`scenes/main/`、`assets/theme/` |
| 存檔 | 累計燃料、今日計入量、日期；自動換日、備份與損壞復原 | `game/scripts/core/save_store.gd`、`scripts/autoload/game_state.gd` |

## 使用者已提出的需求

- 引擎使用 Godot 4.8，以 `game/` 為唯一主專案。
- 美術採「失落文明 × 寫實工業科幻」，起始畫面也要套用。
- 拾取準星使用十字準星。
- 保存燃料進度。
- 目前的成果推送到 `integration/ember-hangar-v0.2`。每次提交與推送都由使用者指示後才執行。

## 下一步

**GDD 09 的交付順序第 1 項：手機任務與 PC 同步測試畫面。** 第一版要先決定帳號、重置時間與同步規則（等使用者決定）。通過條件：綁定帳號；50＋25＋25 到 100，重送或再加 10 仍為 100，PC 顯示一致。

2026-12-23：PC 起始畫面已有自律任務清單、每日事件、護盾、星圖、暫停選單與設定面板。接手者再決定任務清單和「手機任務工具優先」怎麼接：可當作同步測試的 PC 端顯示，或改到手機端。

自律任務清單依規格需要：

- 新增、完成、刪除、復原，可設定每天重複。
- 小／中／大型為 10／25／50 燃料。每日最多 100 計入距離，達上限後仍可完成任務並累積達成率。
- 同一任務一天只領一次；刪除、復原或取消完成後再完成，都不可重複領取。
- 保留每日達成紀錄，供近七日護盾層數使用。
- 接上現有存檔：擴充 `GameState` 的內容，並讓舊版存檔仍可讀取。

之後依 GDD 09 交付順序：第七維修機庫 → PC 飛行與結算（三段輔助、有效時間、成就）→ 月球完整試玩 → 存檔與終局模擬 → 擴充內容。

## 等使用者決定

| 問題 | 目前做法 |
|---|---|
| F 鍵：規格是短按回收、長按抓取、放開拋擲 | 按一次綁定，再按一次放下或收納 |
| 美術：規格仍寫深靛藍圓角與薄荷綠（GDD 09 未提到美術） | 已依使用者指示改為工業科幻，`docs/` 這部分未修改 |
| 序章修復清單 | 2026-12-23 使用者確認：AI 核心之外為船體、反應爐與引擎、導航與雷達、武器四項，已寫入 `game/data/prologue.json` |
| AI 來歷：舊稿「送往過去的節點」與 GDD 09「雙時間線」 | 劇情草案兩案並列 |
| 帳號、重置時間、同步規則（GDD 09 指定第一版先決定） | 尚未決定，目前只有本機存檔 |
| 換日時間：規格只寫「隔日歸零」 | 以電腦當地午夜為準 |
| 飛行、耐久、能量數值 | 全部暫定，在 `game/data/` 的 JSON |
| A1.7、A1.8：`docs/` 寫待設計，`04`、`06` 資料夾寫待確認 | 沒有找到這兩頁的原型檔，需向使用者確認 |
| 舊星艦 Kestrel、Manta、Bastion、Halo、Viper | 模型被 Vesper Lift 取代，未曾提交到 Git。GDD 09 的五種改裝方向（餘燼、雲魟、堡壘、星環、青蛇）看起來對應這五艘，可能需要從 Codex 找回 |

劇情的待確認事項見 [docs/ORVECT-story.md](docs/ORVECT-story.md) 第 5 節；全部尚待決定的 A～H 編號見 [GDD 09 第 07 節](docs/ORVECT-GDD-09.md)。

## 已知限制

- 文明殘片數量與星艦位置不會存檔。
- 「進入新的一天（測試用）」可繞過每日上限，只在開發版顯示；尚未實際匯出過正式版。
- Alt＋Enter 全螢幕後的環視狀態，以及 Alt＋Space 是否叫出 Windows 選單，尚未實測。
- 多個遊戲視窗同時開啟時，後存檔的會覆蓋先前的進度。
- 飛行 HUD 尚未改用共用主題，樣式仍寫在自己的場景裡。
- 舊艦、平台與洞穴背景保留在 `ORVECT_Preview/`。主遊戲使用 `game/assets/models/ember/`。
- `07_Godot_Prompts_開發提示詞` 有部分步驟已完成或做法已改變，以本文件與 `docs/` 為準。
