# 缚风行 1.1 · 角色与动作

## 原片和选帧

角色原画由 Seedream 5.5 生成，绿幕动作片由 MiniMax H3 根据角色参考图生成，视频分辨率为 480×480。模型与提示记录随原片包提供。将原片放在仓库的 `work/atelier/raw/`，保留下列文件名。游戏仅使用 `game/art/cast/` 中的透明图集、姿态表和主角轮廓蒙版，不播放原片。

每张六姿图按三列两行、先上后下读取。下表中的视频帧编号从 0 开始，两端都计入。选帧时避开出画的武器和明显拖影，跑步选取完整步态周期。动态原片保留部分运动模糊，蓄力、命中和收招使用更清晰的独立姿态。

| 角色 | 原画与用途 | 动作片与取帧 |
| --- | --- | --- |
| 镖师 | `hero.png` 是站姿基准。由 `hero_combat.png` 取蓄势、平刺、反斩、腾身、滑铲和受击。由 `hero_throw.png` 取收臂、投镖、拉回、抬手、疾冲和饮药 | `hero_idle.mp4` 取 0–90 每 6 帧，`hero_run.mp4` 取 18–34 每 2 帧，`hero_strike.mp4` 取 24、28、66、72、88、106 衔接连击与流派技 |
| 弯刀沙匪 | 选蒙面的 `blade_b.png`，举刀与下劈分开 | `blade_b_run.mp4` 取 8–42 每 2 帧 |
| 沙弓手 | `bow.png`，备箭、满弓和松弦 | `bow_run.mp4` 取 16–29 逐帧 |
| 铁盾卒 | `guard.png`，举盾、冲撞和破防 | `guard_run.mp4` 取 10–56 每 2 帧 |
| 三名精英 | `blade_elite.png`、`bow_elite.png`、`guard_gold.png`，分别突出赤巾、羽饰和金盾 | 取各自六姿，交替警戒与两张迈步姿势，另按攻击状态切换 |
| 绞线剪傀、铜轮兵、纸鸢 | `puppet.png`、`wheel.png`、`kite.png`，分别以剪刃张合、轮身压低和翅膀起落区分动作 | 取各自六姿，纸鸢按飞行节拍切换展翼和下拍 |
| 铁甲驮将 | `camel.png`，前蹄抬起、俯身冲锋、举戟施放铁雨 | `camel_run.mp4` 取 14–48 每 2 帧 |
| 双生剪傀 | `twins.png` 和 `twins_blue.png`，按敌人编号区分红青两具，举剪与突进各有独立姿态 | 各用六姿，保留不同衣纹和剪刀轮廓 |
| 吞风巨鸢 | `bird.png`，蓄势扬翼、俯冲、受击 | `bird_fly.mp4` 取 32–64 每 2 帧 |

## 本地重建

在仓库根目录用 PowerShell 运行。实测 Python 3.12.2、Pillow 12.2.0、NumPy 2.5.5、opencv-python-headless 5.1.0.95 和 FFmpeg 8.1.1。`ffmpeg` 需在 PATH 中。依赖可装入独立虚拟环境，或将 OpenCV 装在 `work/cast2/deps/`。脚本全程离线处理本地文件。

```powershell
$py = "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe"
$roles = 'hero blade bow guard blade_elite bow_elite guard_elite puppet wheel kite twins twins_blue camel bird'.Split(' ')
& $py -B tools/art/cast.py hero.png --cols 1 --rows 1
& $py -B tools/art/cast.py blade_b.png
& $py -B tools/art/cast.py hero_run.mp4 --start 18 --count 18 --skip 2
& $py -B tools/art/cast_pack.py @roles
```

前三条脚本命令分别生成单帧、六姿与视频选帧预览。可将 `blade_b.png` 换为其他六姿图，`work/cast2/blade_b-0.png` 等正方形绿底单体可作为视频参考。更换原片并保留旧时间戳时，应先运行 `cast.py 新片名.mp4` 刷新逐帧缓存。

默认重建结果在 `work/cast2/game/art/cast/`。确认裁切和锚点正确后再执行下列命令。**`--publish` 会覆盖 `game/art/cast/` 的同名 PNG 和 GDScript 文件。** 若只重做一个角色，将 `@roles` 换成该角色名。

```powershell
& $py -B tools/art/cast_pack.py --publish @roles
& 'D:\Gogot\Godot_v4.8-stable_win64_console.exe' --headless --path game --import
```

## 接入与检查

`cast.py` 估算绿幕色，按透明度投影找分格，清除游离色块，并用邻近实色像素修复视频边缘的溢绿。`cast_pack.py` 对左向姿态做镜像，按两倍逻辑尺寸缩放，输出 14 套图集、213 个姿态及一张主角蒙版。各角色的 `FRAMES` 依次记录图集左上角、宽高、脚底和手腕坐标，每项两数。手腕坐标用于主角绳镖。更换原画或视频后，须重看落脚点、腕部、武器方向和衣角是否被裁掉。

`game/view/actors.gd` 向 `painted_cast.gd` 传入模拟状态。移动动画按实际位移推进。攻击、受击、冲刺和投收镖按战斗帧切换。影子、衣料、武器与手腕共用同一姿态变换。复核时建议查看种子 42 的首房第 70 帧投镖、第 8 房第 165 帧近身重叠及路线 110101 第 12 房第 625 帧巨鸢战，并同时检查低特效。
