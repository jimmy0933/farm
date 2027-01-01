# 怪獸墓園 3D

第一人稱 3D 射擊遊戲，打殭屍、打怪獸。使用 Godot 4.5.2 製作的 Android 原生 App（arm64，Android 7.0 以上，橫向）。

## 操作

| 動作 | 效果 |
| --- | --- |
| 點畫面 | 子彈射向手指點的位置 |
| 按住 | 朝手指連續射擊，靠近左右邊緣會轉身 |
| 左下角拖曳 | 移動，推到底奔跑 |
| 其他地方拖曳 | 轉視角 |
| 右側按鈕 | 手榴彈、換彈、跳（跳起來可躲魔王震波） |

殭屍和木乃伊只會圍過來，不會咬人；要小心的是其他怪物、毒液、火球、雪球和魔王的震波。生命會自動回復。

「設定」裡可以開啟無敵模式，開啟後完全不會受傷，遊戲中也能隨時切換。

## 地圖

共 25 關，每張地圖 5 關，第 5 關是魔王。主畫面「選地圖」可以直接從任何一張開始，全部過關後可挑戰無盡模式。

| 地圖 | 怪物 | 魔王 |
| --- | --- | --- |
| 月夜墓園 | 殭屍、狂奔殭屍、胖殭屍、蝙蝠怪、史萊姆、毒液怪 | 獨眼巨魔 |
| 沙漠遺跡 | 木乃伊、毒蠍 | 巨蠍女王 |
| 冰雪山谷 | 雪人怪、雪怪、冰史萊姆 | 冰霜雪怪王 |
| 熔岩火山 | 骷髏兵、火焰骷髏頭、岩漿史萊姆 | 熔岩巨人 |
| 魔菇森林 | 毒菇怪、巨蜘蛛 | 殭屍王 |

## 開發

```
godot --path .                                             # 執行
godot --headless --path . res://tests/bot.tscn -- god      # 機器人跑完 26 關
godot --headless --fixed-fps 60 --path . res://tests/touch.tscn  # 觸控測試
godot --headless --path . --export-release Android build/MonsterGraveyard3D.apk
```

- `scripts/`：遊戲程式；`shaders/`：材質；`tools/`：產生模型與音效的 Python 程式；`tests/`：測試與截圖
- 新增介面文字時要重新製作 `assets/fonts` 的字型子集，否則缺字

## 素材授權

- 地面、石牆、樹皮等貼圖：[Poly Haven](https://polyhaven.com)（CC0）
- 字型：WDXL Lubrifont TC、Noto Sans TC（SIL Open Font License 1.1）
- 模型、音效、音樂、圖示：本專案自製
