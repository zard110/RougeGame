# 《缚风行》集成接口

Godot 4.8 Standard，根为 game/，逻辑画布 1280×720，Compatibility，60 Hz 物理更新。主场景由 A 管理。

## B 模拟

- res://sim/run.gd 的实例 sim.start(seed_value:int, style:String)，流派为裂甲、牵引、回旋。每帧 sim.step(actions:Dictionary)，仅战斗与选路推进。move 与 aim 为 Vector2，aim 默认 ZERO 自动瞄准。attack 为按住布尔量，dart、skill、dash、potion、interact 为按下脉冲。默认 WASD、J、K、L、Space、Q、E。暂停由 A 处理。
- sim.mode 为 combat/choice/win/loss。sim.room 为单局 1–12，chapter 为 1–3，room_id 为全局 1–18，title 为房名，seed_value 为整数，route 为二进制字符串，upgrades 为强化名数组，stats 为含 hits/kills/flasks/damage/boss_moves 的字典。sim.tick 为整数。sim.events 为单帧事件字典数组，含 type 和 pos。sim.player.style 为中文流派。C 直接读取其余战斗状态，含 enemies/shots/effects/gates/bounds。gates 每项含 pos/title/reward/risk/desc，C 绘制，B 处理靠近按 E。
- 进入房间时 A 调用 sim.story() 获取 Array[String] 台词，胜利调用 sim.ending()。A 负责存档、跳过与回看。sim.snapshot() 返回可用 store_var(..., false) 保存的 Dictionary，sim.restore(data:Dictionary) 恢复。A 以新开局到本次结算的唯一编号去重。
- res://tests/bot.gd 实例 bot.input(sim, route:String='000000', driver:String='full') 返回模拟输入字典。只用于测试。

## C 视听

- res://view/battle_view.gd 为 Node2D，present(sim,settings:Dictionary)。settings.low_fx 为布尔值，settings.keys 为动作名到按键英文简称的字典，移动键 left/right/up/down，其余同模拟输入。中文字体 res://fonts/NotoSansSC.ttf。
- res://art/title.png 为 1280×720 菜单共用底图，左侧暗部，右侧主体。
- res://audio/sound.gd 为 Node，play_music(track:String) 接受 title/battle/boss，play_sfx(id:String) 接受战斗事件与 ui_move/ui_accept，set_volumes(music:float,sfx:float) 为 0–1。

## A 应用

管理输入映射、主菜单、暂停与设置、战绩流派、剧情过场与回看、结算、存档和测试入口。测试参数仅在编辑器构建生效，测试存档独立。正式部分不依赖 tests/。输出放仓库 work/ 或 dist/，不写入 game/。
