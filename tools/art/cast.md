# 缚风行 · 角色与动作

## 1.2 动作及光照

继续使用下文 1.1 的 Seedream 5.5 原画和基础动作片。将新增的四个 MiniMax H3 绿幕原片放入 `work/atelier3/raw/`，画幅为 864×480。帧号从 0 起，逐帧脚底和手腕坐标保存在 `cast_motion.py`。每部片的参考图可用 `--refs` 在 `work/cast3/refs/` 重新生成。

| 原片 | 参考图 | 取帧与用途 |
| --- | --- | --- |
| `hero_walk.mp4` | `hero.png` 的站姿 | 0 至 50 每两帧取一张，26 张组成选路步态，每走 176 逻辑像素循环一次 |
| `hero_dart.mp4` | `hero_throw.png` 第一格 | 20、29、32 至 35、38、43、48、66、81、85、87、88、92、96，共 16 张。投镖前两帧抬手，第三帧出手。收镖时手腕从伸直向胸口回拉。抠除原片手下残留的镖头，飞行的绳镖由战场特效绘制 |
| `hero_swipe.mp4` | `hero_combat.png` 第一格 | 42、47、50 至 52、54、62、74、82、84、85、87、90，共 13 张，组成第一斩和第二斩的回腕 |
| `hero_cut.mp4` | 同上 | 19、33、35、47、55、79、81、84、86、106、111、89，共 12 张。选取踏步刺出、上举和重劈，替换原片中变长的刀刃，使用 `hero_combat.png` 第二格的短镖刃。第 89 帧抠除原片白色刀光 |

在仓库根目录用下列 PowerShell 命令重建到 `work/cast3/game/art/cast/`。Python 包与 FFmpeg 版本见下文。重建只需本地原片，运行游戏不需要这些依赖。

```powershell
$py = "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe"
$roles = 'hero blade bow guard blade_elite bow_elite guard_elite puppet wheel kite twins twins_blue camel bird'.Split(' ')
& $py -B tools/art/cast_motion.py --refs
& $py -B tools/art/cast_pack.py --current @roles
& $py -B tools/art/cast_motion.py
& $py -B tools/art/cast_surface.py
```

`work/cast3/motion.png` 可查看新增的 67 张动作图。基础 213 张加上新增动作共 280 张。游戏按模拟帧选择单一姿态，鞋底、手腕、斜投影、反射与本体共用变换。纵向移动时保留上次水平朝向，快速投收之间保留伸腕姿势。选路时停止采样残留的攻击特效。

`cast_surface.py` 从每个姿态的透明边界、衣褶明暗和高光计算半分辨率的 `*_relief.png`，红绿通道存法线的水平和垂直分量，蓝通道存高光权重。它还从靴底轮廓提取接触点写入 `soles.gd`。`game/view/cast_light.gdshader` 读取场景灯位和采样亮度，镜像时同步翻转法线，计算向光面、冷色背光、地面反光、受击和鞋底的环境遮蔽。近战重叠时增强轮廓内部反差。旧版 `halo.png` 仅保留用于复现 1.1。`cast_shadow.gdshader` 使斜投影和倒影随高度变淡、变柔。

**发布会覆盖主工程同名文件。** 先核对预览和源片路径，确认后按下列顺序发布。若只改动作片，可跳过第一条命令。只要改动任何姿态，都应重新生成法线和接触点。

```powershell
& $py -B tools/art/cast_pack.py --current --publish @roles
& $py -B tools/art/cast_motion.py --publish
& $py -B tools/art/cast_surface.py --publish
& 'D:\Gogot\Godot_v4.8-stable_win64_console.exe' --headless --path game --import
& 'D:\Gogot\Godot_v4.8-stable_win64_console.exe' --headless --path game --script res://tests/choice.gd
```

以种子 42、裂甲流、路线 000000 复查第一房第 65 至 88 帧投收镖、第 92 至 115 帧两次挥击、第 6 房第 74 帧和第 10 房第 174 帧。选路时可交替按左上、直上，再停在旗帜旁移动鼠标，检查朝向、待机和奖励确认。

## 1.1 原版重建记录

### 原片和选帧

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

### 本地重建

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

### 接入与检查

`cast.py` 估算绿幕色，按透明度投影找分格，清除游离色块，并用邻近实色像素修复视频边缘的溢绿。`cast_pack.py` 对左向姿态做镜像，按两倍逻辑尺寸缩放，输出 14 套图集、213 个姿态及一张主角蒙版。各角色的 `FRAMES` 依次记录图集左上角、宽高、脚底和手腕坐标，每项两数。手腕坐标用于主角绳镖。更换原画或视频后，须重看落脚点、腕部、武器方向和衣角是否被裁掉。

`game/view/actors.gd` 向 `painted_cast.gd` 传入模拟状态。移动动画按实际位移推进。攻击、受击、冲刺和投收镖按战斗帧切换。影子、衣料、武器与手腕共用同一姿态变换。复核时建议查看种子 42 的首房第 70 帧投镖、第 8 房第 165 帧近身重叠及路线 110101 第 12 房第 625 帧巨鸢战，并同时检查低特效。
