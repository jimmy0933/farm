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

殭屍只會圍過來，不會咬人；要小心的是毒液、蝙蝠、史萊姆和魔王的震波。生命會自動回復。

共十波，第 5 波獨眼巨魔、第 10 波殭屍王，過關後可挑戰無盡模式。

## 開發

```
godot --path .                                             # 執行
godot --headless --path . res://tests/bot.tscn -- god      # 機器人跑完 12 波
godot --headless --fixed-fps 60 --path . res://tests/touch.tscn  # 觸控測試
godot --headless --path . --export-release Android build/MonsterGraveyard3D.apk
```

- `scripts/`：遊戲程式；`shaders/`：材質；`tools/`：產生模型與音效的 Python 程式；`tests/`：測試與截圖
- 新增介面文字時要重新製作 `assets/fonts` 的字型子集，否則缺字

## 素材授權

- 地面、石牆、樹皮等貼圖：[Poly Haven](https://polyhaven.com)（CC0）
- 字型：WDXL Lubrifont TC、Noto Sans TC（SIL Open Font License 1.1）
- 模型、音效、音樂、圖示：本專案自製
