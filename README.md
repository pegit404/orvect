# ORVECT ｜ 第七維修機庫 V2.3

啟動餘燼號的艦載 AI，操作中央吊臂拆裝核心，或切換到三座維修臂的巡檢視角。這是獨立的 PC 即時 3D 展示，尚未串接正式遊戲存檔。

## 遊戲展示

[下載完整展示分支](https://github.com/pegit404/orvect/archive/refs/heads/demo/awakening-v2.3.zip)，解壓縮後進入 demo 資料夾。展示包分為 8 個檔案，請保留在同一目錄。需安裝 Godot 4.8。

**Windows 10 / 11**　將 Godot 4.8 的 exe 拖到 run_demo.cmd。若 Godot 已加入 PATH，也可以直接雙擊 run_demo.cmd。

**macOS / Linux**　在 demo 目錄執行以下指令。若 Godot 沒有加入 PATH，請將 godot 換成執行檔路徑。

```sh
cat ORVECT.zip.part0[0-7] > ORVECT.zip
unzip -n ORVECT.zip
godot --main-pack ORVECT.pck
```

合併後 ZIP 的 SHA-256 為 `9b57e1699e9e70dc3d3ba3545f343ffa2af899b15e3507928db8828564a3b7fa`。

| 操作 | 功能 |
| --- | --- |
| A | 播放喚醒核心 |
| Esc | 跳過喚醒演出 |
| M | 切換 AI 語音靜音，保留字幕 |
| C | 拆出核心並懸停，再按一次裝回 |
| S | 切換至機械臂巡檢 |
| 空白鍵、R | 暫停或繼續、從頭重播 |
| 1 至 5、滑鼠左鍵拖曳、滾輪 | 維修模式下切換鏡頭、環視、縮放 |

## 影片

- [00-1 喚醒核心](demo/ORVECT_00-1.mp4) · 12 秒，英語配音及繁中字幕
- [中央吊臂拆裝](demo/CoreLift.mp4) · 8 秒
- [維修臂巡檢](demo/ServiceSweep.mp4) · 8 秒

[字型授權](demo/FontLicense.txt)
