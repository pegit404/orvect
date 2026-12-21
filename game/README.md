# ORVECT Godot 專案

這是遊戲本體的 Godot 專案。目前有：

- 起始畫面：示範航行規則（任務燃料、每日上限、距離、航點）。
- 飛行測試場（A1.4 第一步）：可以實際開飛船試操作手感，沒有戰鬥、敵人或任務。

還沒有戰鬥、劇情、存檔。

## 打開專案

1. 開啟 Godot 4.5 以上版本。
2. 在專案管理員按「匯入」，選擇 `game/project.godot`。
3. 打開後按右上角的播放鍵（或 F5）。
4. 看到「ORVECT｜現實自律 × 星際冒險」標題和幾個任務按鈕，就代表成功。按「完成大型任務」，累計燃料和距離會增加；同一天累計超過 100 燃料後，距離不再增加。

## 試飛

在起始畫面按「進入飛行測試（A1.4）」：

1. 點一下畫面，滑鼠會被鎖定，移動滑鼠控制飛船轉向。
2. W/S 前後、A/D 左右、Space/Ctrl 升降、Q/E 滾轉、按住 Shift 衝刺。
3. 按 B 切換飛行輔助：輔助（放開按鍵會停下）→ 進階（保留部分慣性）→ 全手動（放開按鍵繼續滑行）。
4. 按 V 切換遠近視角；按住 Alt 移動滑鼠可環顧四周，放開鏡頭回正。
5. 按 Esc 釋放滑鼠，再按一次回到起始畫面。

手感不對（太快、太慢、轉向太靈敏）可以改 `data/flight_tuning.json` 的數值，數值全部暫定。

如果你的 Godot 版本比 4.5 新，打開時可能會詢問是否轉換專案，選確定即可。

## 資料夾

| 資料夾 | 用途 |
|---|---|
| `scenes/main/` | 起始畫面 |
| `scenes/ui/`、`scenes/levels/`、`scenes/ships/` | 介面、關卡、星艦場景（還是空的） |
| `scripts/core/voyage_rules.gd` | 航行規則計算 |
| `scripts/autoload/game_state.gd` | 全域遊戲狀態（燃料、今日計入量） |
| `scripts/core/flight_model.gd` | 飛行手感計算（推進、阻尼、衝刺） |
| `scripts/ships/` | 星艦與跟隨攝影機 |
| `scripts/levels/flight_test.gd` | 飛行測試場 |
| `data/flight_tuning.json` | 飛行手感數值（暫定） |
| `scripts/autoload/input_setup.gd` | 電腦鍵盤滑鼠操作設定（依 A1.4 規格，暫定） |
| `data/voyage_rules.json` | 燃料、距離、護盾、航點等數值，要改數值就改這裡 |
| `assets/` | 模型、貼圖、音效、字型 |
| `tests/` | 測試 |

## 測試

```
godot --headless --path game --script res://tests/test_voyage_rules.gd
godot --headless --path game --script res://tests/test_flight_model.gd
```

會列出每一項「通過」或「失敗」。

## 狀態

2026-12-21 已用 Godot 4.8 以無介面模式匯入、啟動並通過兩組測試；尚未在編輯器中實際試飛。第一次打開時如果出現錯誤，把錯誤訊息貼給 Claude Code 或 Codex 修正。
