# ORVECT 開發規則（Claude Code 與 Codex 共用）

這份檔案是給 AI 開發助手看的規則。Claude Code 透過 `CLAUDE.md` 讀取它，Codex 直接讀取它。兩邊遵守同一套規則。

## 專案是什麼

ORVECT：現實自律 × 3D 太空飛行冒險 RPG。玩家完成現實任務取得燃料，推動星艦航行並解鎖劇情。開發順序依 GDD 09（H15-C）：手機任務工具優先（帳號、任務、燃料同步），再接 PC 機庫與飛行；手機 3D 戰鬥後置。

設計以這些文件為準，寫程式前先讀相關段落：

- `docs/ORVECT-design.md`：遊戲規則、數值、介面路線（主要依據）
- `docs/ORVECT-GDD-09.md`：第 09 階段開發整合稿；和其他文件不一致時以它為準，標「提案」的仍待確認
- `docs/ORVECT-story.md`：劇情草案
- `prototypes/`：HTML 互動原型，只是介面參考，不是遊戲程式

## 引擎與語言

- Godot 4.8，GDScript。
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
godot --headless --fixed-fps 60 --path game --script res://tests/test_walk.gd
godot --headless --fixed-fps 60 --path game res://tests/test_flight.tscn
godot --headless --path game res://tests/test_main_menu.tscn
godot --headless --path game res://tests/test_save.tscn
godot --headless --path game --script res://tests/test_prologue_rules.gd
godot --headless --path game res://tests/test_prologue.tscn
```

測試不可讀寫玩家存檔：會用到 `GameState` 時，先呼叫 `GameState.open_save()` 換成測試專用路徑，結束後清除。

新增 `scripts/core/` 的規則時，在 `game/tests/` 加對應的測試。提交前執行測試；如果環境裡沒有 Godot，直接說明沒有執行，不要聲稱已通過。

## Git

- 在 `development/` 開頭的分支工作，不要直接提交或推送到 `main`。
- 開始工作前先 `git pull`，確認沒有另一個 AI 正在改同一個檔案。Claude Code 和 Codex 不要同時改同一個檔案。
- 提交說明用繁體中文，簡短描述做了什麼。

## 和使用者溝通

使用者正在學習前端，沒有寫程式經驗。回覆用繁體中文，避免術語；需要使用者操作時，寫出在 Godot 編輯器或 VS Code 裡要點哪裡、看到什麼代表成功。

## Godot 4.x 開發規範

### 核心原則

- **引擎版本**：Godot 4.x，一律使用強型別 GDScript 語法（例如 `var speed: float = 10.0`、`func _physics_process(delta: float) -> void:`）。
- **最小可行原型優先**：每次實作新功能時，先建立可獨立運作的基礎移動、物理與輸入邏輯，確認無報錯後再進行重構或加入視覺特效。
- **節點與場景安全**：修改 `.gd` 腳本時，必須明確列出該腳本需要掛載的節點類型（如 `CharacterBody3D`、`Area3D`）以及預期的子節點名稱，切勿憑空假設不存在的節點路徑。

### 3D 遊戲與狀態機規範

- 3D 移動與旋轉優先使用 `Basis`、四元數（`Quaternion`）或 `lerp_angle` 處理平滑轉向，避免萬向鎖（Gimbal Lock）。
- 複雜角色或載具控制（如太空飛行、第三人稱動作）請拆分為獨立的狀態機（State Machine）或組件腳本，保持單一職責。

## 專案整合狀態

- **唯一的開發資料夾是 `orvect_portable`。** Claude Code 和 Codex 都只在這裡開發，不要在桌面的 `orvect`、`orvect_backup_*`、`orvect_ember_test` 等其他副本修改或提交，避免兩份進度分岔。如果發現自己開在其他資料夾，先停下來告訴使用者。
- `game/` 是唯一的遊戲主專案。原本的 `graybox/` 已併入並移除，歷史保留在 Git。
- `fleet/`（星艦展示庫）與 `ORVECT_Preview/`（序章預覽）是獨立的小型展示專案，不放遊戲邏輯。
