# ORVECT 餘燼號接續紀錄

請在 C:/Users/56535/Desktop/orvect_ember_test 工作，Godot 4.8 專案為 game/project.godot。分支 development/ember-vfx-v1，本機提交 5bd84ec，交接時尚未推送。先確認 Git 狀態，保留本機預覽和 Blender 中間檔。依 AGENTS.md 用繁體中文溝通。

- 飛行測試入口為 game/scenes/levels/flight_test.tscn。整合折疊餘燼號、翻滾回正、太空迷宮、雷射機關、無人機、三核心導航與撤離。英文女聲搭配中文字幕。
- 左鍵雙砲、右鍵蓄力主砲，兩者共用過熱度。暫定滿熱鎖定，停火 0.6 秒後散熱，降到 30% 解鎖。設定在 game/data/ship_stats.json。
- 左上星艦狀態，右上雷達。主畫面與暫停設定都有飛行操作分頁，目前僅查閱，沒有自訂改鍵。
- 已通過 AGENTS.md 八組測試及 test_pause_return.gd。未修改 main。下一步依使用者新指示進行。
