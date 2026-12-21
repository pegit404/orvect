# ORVECT Godot 專案

這是遊戲本體的 Godot 專案骨架。目前只有一個起始畫面，用來確認專案能執行，並示範航行規則（任務燃料、每日上限、距離、航點）。還沒有 3D 飛行、戰鬥、劇情或存檔。

## 打開專案

1. 開啟 Godot 4.5 以上版本。
2. 在專案管理員按「匯入」，選擇 `game/project.godot`。
3. 打開後按右上角的播放鍵（或 F5）。
4. 看到「ORVECT｜現實自律 × 星際冒險」標題和幾個任務按鈕，就代表成功。按「完成大型任務」，累計燃料和距離會增加；同一天累計超過 100 燃料後，距離不再增加。

如果你的 Godot 版本比 4.5 新，打開時可能會詢問是否轉換專案，選確定即可。

## 資料夾

| 資料夾 | 用途 |
|---|---|
| `scenes/main/` | 起始畫面 |
| `scenes/ui/`、`scenes/levels/`、`scenes/ships/` | 介面、關卡、星艦場景（還是空的） |
| `scripts/core/voyage_rules.gd` | 航行規則計算 |
| `scripts/autoload/game_state.gd` | 全域遊戲狀態（燃料、今日計入量） |
| `scripts/autoload/input_setup.gd` | 電腦鍵盤滑鼠操作設定（依 A1.4 規格，暫定） |
| `data/voyage_rules.json` | 燃料、距離、護盾、航點等數值，要改數值就改這裡 |
| `assets/` | 模型、貼圖、音效、字型 |
| `tests/` | 測試 |

## 測試

```
godot --headless --path game --script res://tests/test_voyage_rules.gd
```

會列出每一項「通過」或「失敗」。

## 狀態

這個骨架是在沒有 Godot 的環境中寫成，**尚未在 Godot 編輯器中實際開啟或執行測試**。第一次打開時如果出現錯誤，把錯誤訊息貼給 Claude Code 或 Codex 修正。
