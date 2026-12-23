# 菜单、道具与战斗界面

`game/ui/menu.gd` 绘制标题、菜单、暂停、剧情和结算。`game/view/overlay.gd` 绘制战斗信息、选路镖书、旗帜与机关。字体和按键标签在游戏实时绘制。游戏直接加载 `game/art/overlay/` 的成品 PNG。

## 素材与处理

| 输入 | 制作工具 | 用途 |
|---|---|---|
| 固定种子的分层噪声和短纤维 | `overlay_paper.py` | 生成暖纸、墨底、横向笔触和上下沿晕墨 |
| `paper.png` | `overlay_props.py` | 压低菜单文字背后的描金亮度，保留山纹与飘带。在纸张边缘叠加纤维透明度 |
| `props.png` | `overlay_props.py` | 井字排列的九件道具。按绿色背景与前景的通道差计算透明度，去绿边并保留镂空。绳镖转为向右，齿轮围绕中心旋转 |
| `icons_b.png` | `overlay_icons.py` | 透明底备用图集。战斗栏选用亮银菱形镖、金边战靴和朱印葫芦，沿用原单刀与拳套。输出小图前加强金色外缘 |

标题插画沿用旧版。道具与金笺原画通过 BeefTV 的 `dola-seedream-5-5-261028` 生成，原始提示记录随素材包提供。重新处理已交付原图只需本地工具。

## 重建贴图

需要 Python 3、Pillow 和 NumPy。实测版本为 Python 3.12.2、Pillow 12.2.0、NumPy 2.5.5。将原始素材包解压至仓库根目录，确认 `work/atelier/raw/` 中有表中的三张图片。脚本会覆盖工程的界面贴图，建议先备份本地修改或使用副本。以下 PowerShell 命令按顺序执行，`$G` 指向 Godot 4.8 Standard 控制台程序。

```powershell
py -3 tools/art/overlay_paper.py
py -3 tools/art/overlay_props.py work/atelier/raw
py -3 tools/art/overlay_icons.py work/atelier/raw/icons_b.png --use dart boot flask --compare work/icon-compare.png
& $G --headless --path game --import
```

对照图上排是原图，下排是候选图，每件各展示三个尺寸。只运行第三行并省去 `--use dart boot flask` 时只输出对照图，保留当前游戏图标。

## 复核要点

- 顶部从左至右依次为生命和流派、首领、房间位置。底部的键位、冷却和药瓶数量固定显示。用 [药品 HUD 核查](README.md#药品-hud-核查) 验证 0、1、5 瓶时相邻区域稳定。
- 清场后，左右两侧对应的镖书与红旗使用相同编号。英雄靠近旗帜时，镖书标出已选路线，下沿改为当前互动键和目的地。到石门峡检查锁柱提示能避开盾卒。
- 在设置中把移动改成 PageUp、PageDown、Insert、Delete，把连斩改成 Backspace。核对招式手册分行、序章按键提示、暂停与菜单返回，再恢复默认。
- 下列命令分别复核旗帜、锁柱和满强化暂停页。使用图形环境，输出目录按时间区分。

```powershell
$out = Join-Path $PWD "work/ui-review-$(Get-Date -Format yyyyMMdd-HHmmss)"
& $G --path game --resolution 1280x720 --fixed-fps 60 -- --capture=choice --room=6 "--out=$out/choice"
& $G --path game --resolution 1280x720 --fixed-fps 60 -- --capture=combat --room=2 --route=100000 "--out=$out/lock"
& $G --path game --resolution 960x540 --fixed-fps 60 -- --capture=pause --room=12 "--out=$out/pause"
```
