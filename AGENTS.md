# ORVECT 開發規則（Claude Code 與 Codex 共用）

這份檔案是給 AI 開發助手看的規則。Claude Code 透過 `CLAUDE.md` 讀取它，Codex 直接讀取它。兩邊遵守同一套規則。

## 專案是什麼

ORVECT：現實自律 × 3D 太空飛行冒險 RPG。玩家完成現實任務取得燃料，推動星艦航行並解鎖劇情。電腦版優先，手機版延後。

設計以這些文件為準，寫程式前先讀相關段落：

- `docs/ORVECT-design.md`：遊戲規則、數值、介面路線（主要依據）
- `docs/ORVECT-story.md`：劇情草案
- `prototypes/`：HTML 互動原型，只是介面參考，不是遊戲程式

## 引擎與語言

- Godot 4.5 以上，GDScript。
- Godot 專案在 `game/` 資料夾（`game/project.godot`）。
- 每個變數、參數、回傳值都加上型別，例如 `func distance_km(total_fuel: int) -> int:`。
- 檔名、資料夾、變數、函式用英文 snake_case；註解、畫面文字、提交說明用繁體中文。

## 資料夾

| 位置 | 放什麼 |
|---|---|
| `game/scenes/` | 場景（`.tscn`），依 `main`、`ui`、`levels`、`ships` 分類 |
| `game/scripts/` | 程式（`.gd`），分類和 scenes 對應；`core/` 放不依賴畫面的規則計算；`autoload/` 放全域單例 |
| `game/data/` | 數值與內容資料（JSON） |
| `game/assets/` | 模型、貼圖、音效、字型 |
| `game/addons/` | Godot 外掛 |
| `game/tests/` | 測試 |

## 必須遵守

1. **數值不寫死。** 燃料、距離、難度倍率、評級門檻等數值放在 `game/data/` 的 JSON，程式只讀取。
2. **規格不自己改。** 不要修改 `docs/` 裡已定案的設計。實作時發現規格有問題或不清楚，停下來問使用者，或在回覆中列出，不要自己決定。
3. **暫定內容要標明。** 規格標示「暫定」「待確認」的內容可以先做，但要在程式註解或資料中標出 `暫定`。
4. **按鍵用動作名稱。** 輸入一律用 `game/scripts/autoload/input_setup.gd` 定義的動作名稱（例如 `Input.is_action_pressed("move_forward")`），不要直接判斷按鍵代碼。
5. **規則和畫面分開。** 規則計算放在 `scripts/core/`（不依賴節點，方便測試），畫面和場景只呼叫它。
6. **只用原創內容。** 不使用參考遊戲的角色、模型、介面或素材。外部素材要確認授權並記錄來源。
7. **一次做一件事。** 每次只完成一個小功能，完成後說明改了什麼。

## 測試

在儲存庫根目錄執行：

```
godot --headless --path game --script res://tests/test_voyage_rules.gd
godot --headless --path game --script res://tests/test_flight_model.gd
```

新增 `scripts/core/` 的規則時，在 `game/tests/` 加對應的測試。提交前執行測試；如果環境裡沒有 Godot，直接說明沒有執行，不要聲稱已通過。

## Git

- 在 `development/` 開頭的分支工作，不要直接提交或推送到 `main`。
- 開始工作前先 `git pull`，確認沒有另一個 AI 正在改同一個檔案。Claude Code 和 Codex 不要同時改同一個檔案。
- 提交說明用繁體中文，簡短描述做了什麼。

## 和使用者溝通

使用者正在學習前端，沒有寫程式經驗。回覆用繁體中文，避免術語；需要使用者操作時，寫出在 Godot 編輯器或 VS Code 裡要點哪裡、看到什麼代表成功。
