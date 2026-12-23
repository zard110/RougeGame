# 《缚风行》战场重建

## 底图与运行时资源

三章的 18 张独立场景原画均由 Seedream 5.5 生成。将原图包中的 2560×1440 PNG 放在仓库的 `work/atelier/raw/`。每章第一间文件名省略数字 1，其余数字取章内房间编号，与当局路线无关。

| 章 | 原图名称 | 实机素材 |
| --- | --- | --- |
| 鸣沙古道 | road.png、road2.png 至 road6.png | game/art/stage/road.webp、road2.webp 至 road6.webp |
| 千轮机坊 | mill.png、mill2.png 至 mill6.png | game/art/stage/mill.webp、mill2.webp 至 mill6.webp |
| 逆风天台 | sky.png、sky2.png 至 sky6.png | game/art/stage/sky.webp、sky2.webp 至 sky6.webp |

在仓库根目录运行下列 PowerShell 命令。可将 Godot 路径替换为本机安装的 4.8 Standard 控制台版本。

```powershell
$godot = 'D:/Gogot/Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --script ../tools/art/stage_build.gd
& $godot --headless --path game --import
```

脚本保留原图，将每张画面以 Lanczos 重采样为 1920×1080，再以品质 0.90 编码为 WebP。已有的 WebP 比原图新时会跳过。只重建部分场景可在脚本命令末尾加 `-- road mill5 sky6`。实机直接加载导入后的素材，运行时不需要原图包或网络。

## 1.2 版场景与刀光素材

将 Seedream 5.5 的三张 2560×1440 黑底原画 `sand.png`、`slash_ink.png` 与 `fore.png` 放入 `work/atelier3/raw/`。前两张分别提供扬尘和金白色刀锋，第三张将三章前景分成上、中、下三排。执行下面两步烘焙和导入。

```powershell
& $godot --headless --path game --script ../tools/art/stage_fx.gd
& $godot --headless --path game --import
```

脚本按原画亮度提取透明度，避开砂砾原图的水平底边，保留刀气细丝，并将前景缩放成虚焦边框。运行时只使用 `game/art/stage/dust.png`、`steel.png` 和 `border0.png` 至 `border2.png`。修改原图构图或分辨率时，需要同步检查脚本裁切区。

## 光照、预警与缓存

- `game/view/scenery.gd` 为各房配置主光、地面透视和取景范围。`game/art/stage/ground.gdshader` 让近景、地面和远处的山脊以不同幅度跟随人物移动，并按章节模拟沙尘、机坊蒸汽或山间云雾。人物受光参考当前场景的 80×45 亮度采样图。角色投影按同一帧的姿态和主光计算，靴底接触影读取当前动作的着地点。
- `game/art/stage/ink.gdshader` 从模拟取得攻击圆心、线段、半径、方向、半角及蓄力进度。铁雨、落羽和千羽逐条显示离散弹道，普通射手按实际箭速和存续帧数标出直射路径。冲撞和近战裂隙覆盖整个判伤范围，飞砂厚度随远近变化。风场中的飞叶依照实际推力改变方向。
- `game/art/stage/fx.gd` 沿挥击路径铺设刀锋与扬尘纹理，绳镖使用 `game/art/overlay/dart.png`。`game/view/battle_view.gd` 负责分层和短时震屏。低特效关闭震屏、动态视差、角色投影及大部分浮尘，保留接触影、攻击预警和少量指示风向的叶片。
- 进入房间只持有当前底图。清场后按一个或两个出口异步预取下一房，换房时释放未选路线。选路时退出也会回收后台请求。18 张底图不会一次性预载。按未压缩 RGBA8 估算，单张约 7.9 MiB，三张约 23.7 MiB，该估算不含角色、其他贴图和驱动开销。

## 截图复核

在编辑器构建中，使用正常战斗输入抵达目标房间。以下命令检查第一章首领出招时的近身遮挡，以及回刀巷的飞轮、最后一章的风场和吞风蓄力。输出进入 `work/stage3/` 下的独立目录。

```powershell
& $godot --path game --fixed-fps 60 -- --capture=combat --seed=42 --room=4 --route=110101 --offset=457 --out=res://../work/stage3/iron
& $godot --path game --fixed-fps 60 -- --capture=combat --seed=42 --room=6 --route=000000 --offset=74 --out=res://../work/stage3/mill
& $godot --path game --fixed-fps 60 -- --capture=combat --seed=42 --room=10 --route=000000 --offset=174 --out=res://../work/stage3/gust
& $godot --path game --fixed-fps 60 -- --capture=combat --seed=42 --room=12 --route=000000 --offset=163 --out=res://../work/stage3/bird
```
