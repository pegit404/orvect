# ORVECT

現實自律 × 星際冒險｜手機任務工具優先

[新電腦安裝、語音與完整驗證](SETUP.md) · 整合分支 `development/portable-integration` 使用 Git LFS。

## 專案文件

- [工作交接：完成事項、需求與下一步](HANDOFF.md)
- [遊戲設計文件 GDD 第 09 階段（開發整合稿，含劇透）](docs/ORVECT-GDD-09.md)
- [完整遊戲設計與開發基準](docs/ORVECT-design.md)
- [計畫全景圖（HTML）](docs/orvect-plan.html)
- [劇情續寫草案：第一幕火星～海王星、第二～五幕大綱](docs/ORVECT-story.md)
- [分幕劇情：序章到三個結局，共 19 場](docs/ORVECT-scenes.md)
- [Godot 專案說明](game/README.md)
- [開發工具與素材流程（含模型版本檢查、授權紀錄）](tools/README.md)
- [AI 開發規則（Claude Code／Codex 共用）](AGENTS.md)

目前進度：A1.3 核心航行主畫面已依參考圖修訂；A1.4 電腦飛行與戰鬥 HUD 已加入修訂操作技巧；A1.5 沉浸式劇情已建立互動原型；A1.6 關卡結算介面待確認。A1.1、A1.2 已定案；依 GDD 09，先完成手機帳號、任務與 PC 燃料同步，再接第七維修機庫與 PC 飛行，手機 3D 戰鬥後置。

這個分支含設計文件、獨立 HTML 互動原型及三個 Godot 專案，不含 GitHub Pages 部署設定。

## 電腦介面原型（待確認）
- [A1.3 核心航行主畫面 HTML](prototypes/orvect-a1.3.html)
- [A1.4 3D 飛行與戰鬥 HUD HTML](prototypes/orvect-a1.4.html)
- [A1.5 沉浸式劇情介面 HTML](prototypes/orvect-a1.5.html)
- [A1.6 關卡結算介面 HTML](prototypes/orvect-a1.6.html)
- [原型操作與限制](prototypes/README.md)

## 本機開發成果（Claude Code 與 Codex 整合）

- [遊戲主專案](game/README.md)：用 Godot 4.8 匯入 `game/project.godot`，按 F5，再按「進入飛行測試」。
- [Vesper Lift 星艦展示庫](fleet/)與 [Blender 來源](Blender_Source/)
- [序章場景預覽](ORVECT_Preview/)
- [Godot 4.8 開發提示詞](07_Godot_Prompts_開發提示詞/README.md)
- `01`～`06` 資料夾：產品定位、規則、劇情、介面進度、實測與待決事項整理

