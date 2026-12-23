# ORVECT 工作交接

更新：2026-12-22（依 GDD 09 更新文件）｜分支：`development/integration`｜交接時的程式版本：`21491df`

這份文件給接手的 Claude Code、Codex 或開發者。開發規則見 [AGENTS.md](AGENTS.md)，專案操作見 [game/README.md](game/README.md)。

## 現況

遊戲主專案是 `game/`（Godot 4.8、GDScript、Forward+）。目前可以：在起始畫面累積燃料並自動存檔，進入飛行測試場駕駛 Vesper Lift。還沒有自律任務清單、戰鬥、劇情、帳號或雲端同步。

自動測試全部通過，畫面以截圖檢查過。**使用者尚未回報真人試飛結果**，滑鼠、鍵盤與全螢幕手感都未經確認。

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

1. 切到 `development/integration` 並拉取最新版本。不要從 `development/godot-project` 接續，那是合併前的內容。
2. 用 Godot 4.8 匯入 `game/project.godot`。第一次先執行 `godot --headless --path game --import`。
3. 執行 `AGENTS.md` 列出的六組測試，確認起點正常。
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
- 成果推送到 `development/integration`。每次提交與推送都由使用者指示後才執行。

## 下一步

**GDD 09 的交付順序第 1 項：手機任務與 PC 同步測試畫面。** 第一版要先決定帳號、重置時間與同步規則（等使用者決定）。通過條件：綁定帳號；50＋25＋25 到 100，重送或再加 10 仍為 100，PC 顯示一致。

2026-12-23：上述 PC 起始畫面的自律任務清單、每日事件、護盾、星圖、暫停選單與設定面板已備份到 `development/desktop-wip`，並在同一分支合併了序章第一步（第七維修機庫、喚醒 AI 核心、序章進度存檔，見 `game/scenes/levels/hangar.tscn`）。之後的 `integration/ember-hangar-v0.2` 分支換上餘燼號與新機庫模型，並加入維修材料（依任務大小 1／2／5 份、每日 10 份、四項共 30 份，暫定）。`hangar_07.glb` 匯出時把四個材質（Oil stained concrete、Brushed deck、Chipped lacquer、Oxidized wall）的顏色貼圖誤接到法線貼圖，造成地板與牆面變成黃綠色；已直接修正 GLB。**Blender 來源不在儲存庫，下次匯出前要先在 Blender 改正法線節點，否則問題會回來。**船體修復後會播放約 16 秒的簡短演出：左側機械臂取下 EMBER 舊外板、換上新板並焊接（場 03 簡短版，暫定；`game/scripts/levels/hull_repair.gd`，外板由 `wing_plate.gd` 在載入時從 `EmberWings` 拆出，機械臂關節由 `game/scripts/core/arm_solver.gd` 計算，時間與位置在 `game/data/prologue.json` 的 `hull_repair`），還沒有音效。重新匯出 `hangar_07.glb` 時請保留 `EmberWings`、`Arm1_*` 的節點名稱與外板外形。接手者再決定任務清單和「手機任務工具優先」怎麼接：可當作同步測試的 PC 端顯示，或改到手機端。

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
- `Vesper_Lift.glb`（約 27 MB）在四個資料夾各有一份，更新模型時要同步。
- `assets/materials/hull_paint.tres` 目前沒有使用；`fleet_accent_*` 只供已移除的舊艦使用。
- `07_Godot_Prompts_開發提示詞` 有部分步驟已完成或做法已改變，以本文件與 `docs/` 為準。
