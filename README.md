# 缚风行 1.3.1

大漠停风第三年，镖师循着一根逆风而动的红绳，闯过鸣沙古道、千轮机坊和逆风天台。每章穿过入口和两处分岔，击败守关首领。三章共 18 间，单局走过 12 间，六次二选一组成 64 条路线。

## 开始游戏

| 版本 | 打开方式 |
|---|---|
| Windows 原版 | 在 Windows x86-64 上完整解压，双击 `FufengXing.exe`，保留同目录的 `FufengXing.pck`。 |
| 网页版本机包 | 在 Windows 上完整解压 `FufengXing-Web-Windows.zip`，保留 `site/` 文件夹，双击 `FufengXing.exe`。默认浏览器会打开 <http://127.0.0.1:18756/>。游玩期间保留启动窗口，结束后关闭它即可。 |
| 网页版静态站 | 将 `FufengXing-Web.zip` 解压到静态服务器，访问对应网址。可部署在子目录。直接双击 `index.html` 无法运行。 |

游玩无需安装 Godot。网页版请用支持 WebGL 2、WebAssembly 和 DecompressionStream 的新版浏览器。触屏设备建议横屏，轻触菜单选择，进入战斗后用左侧摇杆和右侧动作键。键鼠玩家用方向键或鼠标选择菜单，回车确认。Esc 跳过剧情、暂停或返回，F11 切换全屏。

## 新手教学

**第一次打开，按一次回车或点“启程”就能开始。** 跟着画面提示走近沙匪，每次出招成功后，游戏会展示效果，再带你练下一招。最后走到红旗旁接镖，自动以裂甲流进入断铃驿。

| 入门顺序 | 默认操作 | 效果 |
|---|---|---|
| 移动连斩 | 用 W、A、S、D 走近沙匪，按住 J 或鼠标左键 | 连续命中三刀，第三刀伤害最高 |
| 看招闪避 | 红圈出现后按空格，可用 W、A、S、D 指定方向 | 快速离开落刀范围，起步时短暂无敌 |
| 饮药回春 | 受伤后按 Q | 消耗一瓶药，恢复 42 点生命 |
| 收镖破甲 | 用 K 或鼠标右键投镖，红绳穿过铜轮兵时再按一次 | 收镖削去两层护甲，让目标眩晕 |
| 流派试招 | 按提示分别用 L 试招，回旋时贴近铁卫 | 裂甲击碎重甲，牵引拉近敌人，回旋持续攻击 |
| 接镖出发 | 走近红旗按 E | 接下第一趟镖，进入正式旅程 |

按 Esc 或点网页版暂停键，可以重练本段、查阅招式手册、改键或返回标题。想直接进入主线，在暂停菜单选“跳过教学”。中途退出后，选“继续入门”会从当前这段的开头接着练。

已有未完成的旅程时，标题默认选中“继续旅程”。想从头练习，可选“重温教学”，练完或提前结束都会回到标题，原旅程保持不变。练习时试用的流派不会提前解锁，练习成绩也不计入战绩。

## 正式旅程

键盘攻击自动瞄准，鼠标攻击朝向光标。先把镖钉在远处，再移动到敌人的另一边，等红绳穿过敌人时收镖破甲。用同一招触发锁柱。暂停后可看当局强化效果和招式手册、改键、调音量和切换低特效。按键设置里，选中动作后按下新键。已有绑定会自动对调，Esc 取消本次改键。

清场后先读左侧镖书，比较每条路的危险和奖励。右侧红旗下的「壹」「贰」对应两份镖书。靠近时，镖书会亮起“已选中”，屏幕下方显示目的地。按互动键才会进入下一间。底部招式旁的数字是冷却剩余秒数，右侧葫芦旁的数字是药瓶余量。

首局用裂甲。打过铁甲驮将后结算解锁牵引，抵达第八间或完成三次结算解锁回旋。主动放弃一局不会增加结算次数。战败或通关会清除当局强化，保留战绩、流派、故事与设置。

退出前建议暂停并选“保存并返回标题”。游戏在换房、开放选路和暂停时也会写入记录。结算用时含战斗与选路，不计对白与暂停。

- Windows 原版存档在 `%APPDATA%\FufengXing`。退出后一起备份 `journey.0` 和 `journey.1`。两个文件交替写入，读取时优先使用最近的有效记录。
- 网页版在浏览器的 `localStorage` 中交替保存两份记录，与 Windows 原版存档独立。续玩请使用同一浏览器、用户资料和来源（协议、主机名、端口）。本机包默认使用 `127.0.0.1:18756`。清除站点数据或退出无痕会话可能丢失进度。若页面提示“存档仅本次有效”，请在下次开始前允许浏览器保存站点数据。

1.3.1 沿用 1.1、1.2 和 1.3.0 的存档与设置。若此前只练过部分招式，首次入门会按新顺序从第一段未完成的练习开始，后续按顺序连练。三章和首领战各有配乐，同一章节的普通房间连续播放。切换曲目时交叉淡入淡出。可以在设置中分别调节音乐与音效。音频重制步骤见 [原画与音频](tools/art/README.md)。

## 从源码运行

以下命令在仓库根目录使用 PowerShell。假设 Godot 4.8 Standard 控制台程序已在 PATH 中。如未加入 PATH，可将下方首行替换为 `$G = (Resolve-Path ../../Gogot/Godot_v4.8-stable_win64_console.exe).Path`，该相对路径适用于本机仓库，其他目录请按实际位置调整。首次运行先导入资源，或在项目管理器打开 `game/project.godot`。采用兼容性渲染器、1280×720 逻辑画布及 60 Hz 物理更新。

```powershell
$G = (Get-Command Godot_v4.8-stable_win64_console.exe).Source
& $G --headless --path game --import
& $G --path game
```

`game/app` 负责场景切换、输入、持久化，`game/ui` 绘制菜单和过场。`game/sim` 负责战斗与关卡，`game/view`、`game/art`、`game/audio` 提供战场画面和声音。模块接口见 [docs/contract.md](docs/contract.md)。菜单、道具和战斗界面的制作与检查见 [tools/art/overlay.md](tools/art/overlay.md)。

## 可选的余烬工坊

本地工作台需要 Python 3.10+ 和余烬工坊 1.1.0 的完整插件目录。默认寻找 `work/deps/ember-forge-codex/plugins/ember-forge/studio/launch.py`，可通过参数选择已有安装。脚本启动仅绑定 `127.0.0.1` 的服务，打开 `game/`，工作区在 `work/studio/`。按 Ctrl+C 结束。不自动安装依赖。

```powershell
./tools/studio.ps1 -Godot $G
./tools/studio.ps1 -Godot $G -Launcher ../ember-forge/studio/launch.py -Python py -Workspace ./work/studio -NoBrowser
```

任选上面一条。第二条会在控制台打印本机网址。工坊只用来检查和预览，运行游戏或重建发行包无需安装。

## 自动测试

测试脚本使用仓库的 `work/` 目录，应用测试在独立目录保存。检查退出码、成功标记和日志，并排查引擎脚本错误。自动玩家根据当前战况提交输入。测试结果反映该策略的表现。

```powershell
& $G --headless --path game --script res://tests/app_suite.gd
& $G --headless --path game --script res://tests/training_app.gd
& $G --headless --path game --script res://tests/training_sim.gd
& $G --headless --path game --script res://tests/choice.gd
& $G --headless --path game --script res://tests/journey.gd
& $G --headless --path game --script res://tests/sim_edges.gd
& $G --headless --path game --script res://tests/sim_campaign.gd -- --seed=42 --route=all --driver=full
```

- `APP_OK` 覆盖菜单返回与翻页、改键、序章阅读、暂停、断点续玩、存档损坏回退和结算去重。
- `TRAINING_APP_OK` 检查一次确认后从入门接到主线、改键、触控、重练、跳过、断点续练、重温和旧版旅程恢复。另用 `training_sim.gd` 检查每段动作和完成条件。
- `CHOICE_OK` 检查清场后在红旗旁停留、斜行改直行、主动转身与领取奖励，并验证录像按设定帧数停留。
- `JOURNEY_OK` 从标题选择裂甲，每一间检查配乐、保存再继续。自动玩家通关后重试牵引、战败重试回旋、回看结局并续玩。
- `sim_campaign.gd` 支持六位路线或 `all`，上路为 0，下路为 1。策略可选 `basic`、`dodge`、`full` 或 `all`，可用 `--trace=1` 记录逐帧输入。

## 实机画面、录像与运行帧率

以下参数仅编辑器构建读取。图形取帧需有显示环境，`--headless` 可快速复跑输入并写日志。每次用新的输出目录，避免同名图片和日志覆盖。PNG 取自游戏视口，录像使用 Godot Movie Maker 的项目分辨率。

```powershell
$out = Join-Path $PWD "work/frame-$(Get-Date -Format yyyyMMdd-HHmmss)"
& $G --path game --resolution 1600x900 --fixed-fps 60 -- --capture=boss --room=4 --offset=160 --route=000000 --seed=42 "--out=$out"
$film = Join-Path $PWD "work/movie-$(Get-Date -Format yyyyMMdd-HHmmss)"
New-Item -ItemType Directory -Path $film | Out-Null
& $G --path game --fixed-fps 60 --write-movie "$film/demo.avi" -- --capture=onboarding --frames=2820 --movie-only=1 "--out=$film"
& $G --path game --resolution 1920x1080 -- --capture=boss --room=4 --benchmark=600
```

- `--capture` 支持 title、styles、settings、bindings、records、guide、story、combat、choice、boss、pause、archive、continue、confirm、ending、win、loss。剧情用 `--page=1` 查看第二段。`--room` 是单局第几间，`--offset` 是进入该房间后模拟的帧数。目标由真实输入推进至指定状态，无法抵达时报错。每次写出 `replay.jsonl`。
- `--capture=onboarding` 从新档标题按一次回车，按提示模拟键盘操作，连续练到接镖并进入主线。默认完整阅读剧情，`--story-sec=3` 可改成每段停留三秒。单独查看某段可用 `--capture=training --stage=4`，按教学顺序从 1 到 6 编号，第四段是收镖破甲。加 `--pause=1` 可查看教学暂停菜单。
- `--frames=N` 连续输出 N 帧。录像时使用 `--movie-only=1` 省去逐张 PNG 并在末尾四帧释放音频。`--choice-sec` 设置抵达正式关卡出口后等待的秒数，默认 0。
- `--capture=hud --flasks=0` 为独立构造的界面压力测试，可改为 1 或 5，含低血量、技能冷却、底边站位及双预警。该画面不可作为通关证据。`--low-fx=1` 可关闭部分特效。
- `--benchmark=600` 预热 30 帧后采集 600 个实际渲染间隔，不保存图片。保持图形渲染，不加 `--fixed-fps`。输出平均帧率、帧时分位数、分辨率、显卡与垂直同步模式。

## Web 导出和打包

在 Windows 上使用 Godot 4.8 stable Standard 和 PowerShell，沿用上面的 `$G`。脚本会在 `work/webbuild/` 下复制独立工程，优先复用本机模板，缺失时经 Godot 官方下载源获取并校验单线程 Web Release 模板。无需修改全局设置。推荐安装可选的 fontTools 以生成覆盖游戏文本的字体子集。

```powershell
py -3 -m pip install --target work/webbuild/lib fonttools==4.69.1
$out = Join-Path $PWD "work/webbuild/web-$(Get-Date -Format yyyyMMdd-HHmmss)"
./tools/build-web.ps1 -Godot $G -Destination $out -FontToolsPath work/webbuild/lib
Compress-Archive -Path "$out/site/*" -DestinationPath "$out/FufengXing-Web.zip"
Compress-Archive -Path "$out/local/*" -DestinationPath "$out/FufengXing-Web-Windows.zip"
```

没有 Python 时跳过第一行并省略 `-FontToolsPath work/webbuild/lib`，构建会保留完整字体。仅生成静态站时，给构建命令加 `-SiteOnly` 并省略最后一行。站点使用 WebGL 2 和单线程 WebAssembly，无需跨源隔离。模板离线安装、分块加载、本机启动参数和部署注意事项见 [Web 构建与部署](tools/web-server/README.md)。

## Windows 导出和成品回归

在 Godot 标准位置安装 4.8 匹配的导出模板，使用空的输出目录。发布预设为 Windows Desktop、x86-64 Release、外置 PCK，文件与产品版本为 1.3.1.0，包含 ICU 数据并排除 `tests/`。构建脚本附带游戏说明、引擎第三方版权和两份字体许可。

```powershell
$dest = Join-Path $PWD "dist/win-$(Get-Date -Format yyyyMMdd-HHmmss)"
./tools/build.ps1 -Godot $G -Destination $dest
py -3 tools/windows_keys.py "$dest/FufengXing.exe" --godot $G
```

第二条命令需要 Windows 和 Python 3。工具用单独的 APPDATA 启动两次成品，只向核对过进程号的游戏窗口投递键盘消息。每次正常关闭后复制存档，用 Godot 独立断言同局、同房、战斗帧增长且两次都有挥刀。核对 `WIN_SAVES_OK` 和 `WIN_KEYS_OK`。

引擎使用 [Godot](https://godotengine.org/license/)。字体来自 Google Fonts 的 Noto Sans SC 和 Ma Shan Zheng，授权见 [OFL.txt](game/fonts/OFL.txt) 与 [MaShanZheng-OFL.txt](game/fonts/MaShanZheng-OFL.txt)。
