# ORVECT Godot 專案

這是遊戲本體的 Godot 專案。目前有：

- 起始畫面：示範航行規則（任務燃料、每日上限、距離、航點）。
- 飛行測試場（A1.4）：三級飛行輔助、滾轉、衝刺能量、碰撞與耐久、物件綁定、HUD，以及失落文明遺跡場景。
- 地面行走原型：`scenes/levels/walk_test.tscn`，獨立測試場景。
- 序章第一步（Chapter 00）：第七維修機庫，喚醒 AI 核心，播放「艦長，歡迎回來。」播報。

- 本機存檔：自動保存累計燃料、今日計入量、日期與序章修復進度。

還沒有戰鬥、劇情、帳號與雲端同步。文明殘片數量與星艦位置還不會存檔。

## 打開專案

1. 開啟 Godot 4.8。
2. 在專案管理員按「匯入」，選擇 `game/project.godot`。
3. 打開後按右上角的播放鍵（或 F5）。
4. 看到左側的「ORVECT」面板和右側緩慢旋轉的星艦，就代表成功。按「大型任務」，累計燃料和距離會增加；同一天累計超過 100 燃料後，距離不再增加。

## 序章

在起始畫面按「序章機庫」：

1. 畫面是固定視角的地下機庫，中央是沉睡的餘燼號，右側是五個部位的清單和目前的維修材料。
2. 按「00-1 喚醒核心　AI 核心」，艦體燈光會慢慢亮起，下方先以較淡的字顯示三句系統播報，最後才是「艦長，歡迎回來。」只有這一句之後會配音。按 Enter、空白鍵或點字幕可以跳過。
3. 喚醒後，其餘四個系統可用維修材料修復，順序自由：船體 6 份、反應爐與引擎 10 份、導航與雷達 7 份、武器 7 份。修好船體會播放約 16 秒的左翼換板演出（取下舊外板、換上新板、焊接；簡短版，點一下畫面可跳過），其餘三項的演出還沒加入。開發版的清單會多一個「重播船體修復（開發用）」按鈕。
4. 完成今日任務可取得材料：小型 1 份、中型 2 份、大型 5 份，每日最多 10 份。
5. 喚醒、修復和材料都會存檔。

部位、材料數量與播報文字在 `data/prologue.json`，全部暫定。

## 試飛

在起始畫面按「進入飛行測試」：

1. 點一下畫面，滑鼠會被鎖定，移動滑鼠控制飛船轉向。
2. W/S 前後、A/D 左右、Space/Ctrl 升降、Q/E 滾轉、按住 Shift 衝刺。
3. 按 B 切換飛行輔助：輔助（放開按鍵會停下）→ 進階（保留部分慣性）→ 全手動（放開按鍵繼續滑行）。
4. 按 V 切換遠近視角；按住 Alt 移動滑鼠可環顧四周，放開鏡頭回正。
5. 靠近物件，準星會自動吸附；按 F 綁定，再按 F 放下貨櫃或收納文明殘片。
6. 高速撞擊會扣耐久，歸零後星艦會重置。衝刺會消耗能量，耗盡後要先放開 Shift。
7. 按 Esc 暫停並釋放滑鼠，再按一次繼續。可從暫停選單返回主畫面或離開遊戲。主畫面及暫停選單的「設定」可調整主音量、滑鼠靈敏度、全螢幕與飛行資訊。設定與艦載語音開關會自動保存在 user://settings.cfg。

手感不對（太快、太慢、轉向太靈敏）可以改 `data/flight_tuning.json`；耐久、能量與互動數值在 `data/ship_stats.json`。數值全部暫定。

## 存檔

- 每次完成任務都會自動儲存，位置在 `%APPDATA%\Godot\app_userdata\ORVECT\save.json`；`save.backup.json` 是前一次的備份。
- 換日以電腦當地午夜為準（暫定）：今日計入量歸零，累計燃料不變。把電腦時間調回過去不會歸零。
- 存檔損壞時會改讀備份，損壞的檔案改名為 `save.damaged-…json` 保留。
- 想重新開始：關閉遊戲後，把這個資料夾裡 `save` 開頭的檔案移到別處。
- 「進入新的一天（測試用）」只在開發版顯示，正式匯出的遊戲不會出現。

## 資料夾

| 資料夾 | 用途 |
|---|---|
| `scenes/main/` | 起始畫面 |
| `scenes/levels/`、`scenes/ships/`、`scenes/props/`、`scenes/ui/` | 關卡、星艦、可互動物件、HUD |
| `scripts/core/` | 航行規則、飛行手感、星艦數值、存檔讀寫（不依賴畫面） |
| `scripts/autoload/` | 全域遊戲狀態與自動存檔、鍵盤滑鼠設定 |
| `scripts/ships/` | 星艦、攝影機、物件互動、外觀；`states/` 是巡航／衝刺／失效狀態 |
| `scripts/components/` | 耐久、衝刺能量、可互動標記 |
| `scripts/levels/environment/` | 隕石、遺跡、桁架、微塵 |
| `data/` | 飛行手感、星艦能力、航行規則的數值 |
| `assets/theme/` | 介面共用主題（顏色、按鈕、面板），新頁面請沿用 |
| `assets/` | 模型、材質、著色器、貼圖、音效、字型 |
| `tests/` | 測試 |

## 測試

```
godot --headless --path game --script res://tests/test_voyage_rules.gd
godot --headless --path game --script res://tests/test_flight_model.gd
godot --headless --fixed-fps 60 --path game --script res://tests/test_walk.gd
godot --headless --fixed-fps 60 --path game res://tests/test_flight.tscn
godot --headless --path game res://tests/test_main_menu.tscn
godot --headless --path game res://tests/test_save.tscn
```

會列出每一項「通過」或「失敗」。

## 狀態

2026-12-21：`graybox/` 原型已併入，自動測試在 Godot 4.8 通過，畫面以截圖檢查過。滑鼠、鍵盤與全螢幕的實際手感尚待試玩。
