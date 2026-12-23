# 缚风行 · 原画与音频

以下 PowerShell 命令从仓库根目录运行。游戏直接使用 `game/` 下的素材，运行游戏无需 Python 或 FFmpeg。

## 1.1 版原画与动画

- 保留 1280×720 标题插画 `game/art/title.png`，来源见 [标题及旧版提示词](prompts.md)。
- 新版插画通过 BeefTV 使用 `dola-seedream-5-5-261028` 生成，动画素材使用 `minimax-h3-beeftv` 的 480p 输出。原始素材包可解压至仓库根目录，素材和提示记录分别位于 `work/atelier/raw/` 与 `work/atelier/prompts.json`。
- [场景与战场](stage.md) 说明关卡场景的制作和接入。
- [角色与动作](cast.md) 说明角色图集及动画的制作。
- [菜单、道具与战斗界面](overlay.md) 说明金笺底纹、道具抠图、分辨率适配和实机取帧。界面资源在 `game/art/overlay/`，重制工具以 `overlay_` 开头。
- Ma Shan Zheng 与 Noto Sans SC 字体的授权文件分别为 `game/fonts/MaShanZheng-OFL.txt` 和 `game/fonts/OFL.txt`。

## 音频重生成

`score.py` 用 NumPy 按曲谱合成拨弦、笛、鼓、铃和动作声，无外部采样。实测环境为 Python 3.12.2、NumPy 2.5.5、FFmpeg 8.1.1，需能从 PATH 调用支持 `libvorbis` 的 `ffmpeg`。道具图集处理和下方 HUD 核查还需要 Pillow。

**执行前先备份本地修改。** 脚本按自身路径定位 `game/audio/`，会直接覆盖 3 首立体声 OGG 和 19 个单声道 WAV。更换当前工作目录无法重定向输出。试作可在仓库副本中运行。

```powershell
$py = py -3 -c "import sys; print(sys.executable)"
$godot = (Resolve-Path ../../Gogot/Godot_v4.8-stable_win64_console.exe).Path
& $py tools/art/score.py
& $godot --headless --path game --import
```

`game/audio/sound.gd` 在运行时开启循环，同曲切房时延续播放，最多同时播放五个音效。可用 `ffmpeg -i game/audio/battle.ogg -af ebur128=peak=true -f null -` 检查末尾的真峰值。当前三曲实测均为 −3.8 dBFS。

## 药品 HUD 核查

沿用上面的 `$py`、`$godot` 路径。实测 Pillow 12.2.0。使用 Godot 编辑器可执行文件和有图形输出的窗口，在独立目录生成同分辨率、同状态的 0、1、5 瓶压力测试截图。

```powershell
$size = '1280x720'
$out = Join-Path (Get-Location) ("work/hud-$size-" + [guid]::NewGuid())
foreach ($n in 0,1,5) {
    & $godot --path game --resolution $size -- --capture=hud "--flasks=$n" "--out=$out/$n"
    if ($LASTEXITCODE -ne 0) { throw "取帧失败 $n" }
}
& $py tools/art/check_hud.py "$out/0" "$out/1" "$out/5"
```

也可按相同顺序传入三个 PNG。工具比较药品数量、相邻标签和冷却区的像素，只有数量区应变化。成功输出 `HUD_OK`。它不识别文字，仍需目视核对数字、预警与人物是否被遮挡。修改 `$size` 可复测其他分辨率。
