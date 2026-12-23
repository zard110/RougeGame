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

## 光照、预警与缓存

- `game/view/scenery.gd` 单独设置每房主光位置、地面透视和取景范围。`game/art/stage/ground.gdshader` 连续采样整张画，随视距叠加轻微视差、雾气、反弹光和暗角。室内加强间接光，逆光地面会降低高频反差。脚下明暗采自一张 80×45 的本房亮度参考图。每个角色按当前动作投下剪影，靴底再加短距接触影。低特效关闭动态视差、尘点和动作投影，保留接触影与攻击边界。
- `game/art/stage/ink.gdshader` 使用战斗模拟给出的圆心、线段、半径、方向、半角与蓄力时间。大扇面保留每一条实际弹道，风场流线跟随推力方向。`game/art/stage/fx.gd` 缓存刀光、命中和飞矢的矢量笔触，并引用 `game/art/overlay/dart.png` 绘制绳镖。角色贴身时刀光位于主角与敌人之间。`game/view/battle_view.gd` 负责最终叠放顺序。
- 进入房间只持有当前底图。清场后按一个或两个出口异步预取下一房，换房时释放未选路线。选路时退出也会回收后台请求。18 张底图不会一次性预载。按未压缩 RGBA8 估算，单张约 7.9 MiB，三张约 23.7 MiB，该估算不含角色、其他贴图和驱动开销。

## 截图复核

在编辑器构建中，使用正常战斗输入抵达目标房间。以下命令检查第一章首领出招时的近身遮挡，以及最后一章的风场。输出进入 `work/stage2/` 下的独立目录。

```powershell
& $godot --path game --fixed-fps 60 -- --capture=combat --seed=42 --room=4 --route=110101 --offset=457 --out=res://../work/stage2/iron
& $godot --path game --fixed-fps 60 -- --capture=combat --seed=42 --room=12 --route=000000 --offset=81 --out=res://../work/stage2/bird
```
