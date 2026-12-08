# 栖间 · Afterlight

七号住宅是一套可以住下来的第一人称公寓。卧室的门通向客厅和开放厨房，推开客厅玻璃门就是阳台。夜里可以只留一盏地灯。第二天回到同一个存档，昨晚的灯光、桌上的东西、冲好的底片和写到一半的信都还在。

## 从 main 拉取并运行（Windows x64）

**旧版直接下载：** 到 [v1.6.0 Windows 正式版](https://github.com/ckdavid233/Room/releases/tag/v1.6.0) 下载 `Afterlight-1.6.0-Windows-x64.zip`，完整解压后双击 `Afterlight.exe`。无需安装编辑器。不要误下载 GitHub 自动生成的 Source code 包。

旧版安装包不包含下文的林溪、涉水或极光校准场更新。要运行当前提交或编辑工程，请用下面的命令从 main 构建。

**准备：** Git、[Python 3.11+](https://www.python.org/downloads/windows/)、[PowerShell 7 (`pwsh`)](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows)、可用的 `curl.exe`，以及支持 AVX2 等指令的 x64 CPU 和支持 Vulkan 1.2 的显卡驱动。光追显卡不是必需的，无法使用光追时会退回 Forward+ 光栅。[引擎要求与下载](https://github.com/vorvek/Faster-Godot/releases/tag/faster-godot-4.6.4)。首次取引擎和导出模板需要访问 GitHub。

在 PowerShell 运行：

```powershell
git clone --branch main https://github.com/ckdavid233/Room.git
cd Room
python tools/get_engine.py
pwsh -NoProfile -File tools/build.ps1 -Compact
.\Windows\Afterlight.exe
```

- 构建会导入原生资源、做无窗口启动检查，再生成 `Windows/Afterlight.exe`。不必装 Blender、Node.js 或 npm 依赖；Godot 场景及运行时所需资产已经在 Git 中。 可省略 `-Compact` 生成标准导出；启用时，仅合并内容完全相同的室内贴图，并逐项验证游戏包。
- **直接编辑运行：** 先完成 `python tools/get_engine.py`，打开 `%LOCALAPPDATA%\AfterlightTools\FasterGodot-4.6.4\Faster-Godot_v4.6.4_win64.exe`，在项目管理器导入 `native/project.godot`，导入完按 F5；也可执行 `& "$env:LOCALAPPDATA\AfterlightTools\FasterGodot-4.6.4\Faster-Godot_v4.6.4_win64.exe" --editor --path .\native`。不要用普通 Godot 替代来复现定制光追。
- **下载报错：** 在上面的引擎发行页手动下载 `Faster-Godot_v4.6.4_win64.exe.zip` 和 `Faster-Godot_v4.6.4_export_templates.tpz` 到同一个引擎缓存目录，保持原文件名，再跑 `python tools/get_engine.py`。脚本会校验这两个压缩包并解包。缓存与项目分开；重复构建不重复下载已验证的文件。
- **进游戏：** WASD 移动，鼠标看向物品，E 互动，F1 看全屋，F6 看当前步骤，Esc 暂停。不要只在卧室找内容：木移门通客厅和厨房，厨房旁是洗漱间，客厅玻璃门通阳台。

## 按 Git 提交识别构建

游戏版本号留给正式发版，日常开发不随每次修改递增。Windows 导出会把完整 Git 提交写入 `Windows/BUILD.json`，游戏设置页显示 10 位短号；如果构建范围内还有未提交改动，会明确标记「本地修改」。

从已提交源码复现：`pwsh -NoProfile -File tools/build.ps1 -Compact -RequireCommitted`。该参数会拒绝有未提交源码的构建。仓库仅提交游戏源码、运行需要的资产和许可；安装包、外部草稿和本机存档不进入 Git。

## 近期画面打磨（按提交追踪）

### 林溪值守屋、涉水与前院观察

- 前院门外沿石路走到邮筒与花圃之间，对准带「林溪小径」标牌的石灯按 E。先空出手；准星对准灯头或石座均可。沿岸去值守屋，可推门进入、翻巡溪簿、开关桌灯；返回石灯按 E 或 Esc 回前院。
- 空格可跳，不能二段跳。林溪有真实可攀的低岩，站近后按 E 可上去；通道或落脚点被挡住就不能硬穿。浅滩是实际涉水路线：水花和波纹按脚步触发，裤脚湿线随涉水深度变化，出水后的鞋印只留在地面并逐渐淡去。
- 前院花圃保留原有播种、浇水与插瓶，加入实物鸟浴盆和观察牌。用浇水壶对准水盆按 F，退向长椅等鸟落下，看到它饮水时按 E 记录。
- 从卧室电脑工作台按 B，或点击「极光校准场」，进入独立的三维工业大厅。用虚构光脉冲装置击中移动校准盘；一轮 45 秒，Esc 回电脑，不写住宅存档。

**实现与对照。** 环境指路参考 Sucker Punch 的 [区分主构图与程序化植被](https://blog.playstation.com/2020/07/09/crafting-the-world-of-tsushima/) 和 [用风与动物反馈引导探索](https://blog.playstation.com/?p=345372)。溪水实际复用了 [Waterways](https://github.com/Arnklit/Waterways) 的 MIT 双相流动采样（见 `Licenses/Waterways.txt`），不安装其旧版编辑器插件。庭院蔓长春花为 [Poly Haven 的 CC0 模型](https://polyhaven.com/a/periwinkle_plant)。
`tools/forest_benchmark.ps1 -Quality 3 -FixedScale .65 -RenderSize 1920x1080` 测量同一条实际步行路线；使用相同机器、设置和画面尺寸比较 CPU/GPU 时间、P50/P95 和三角形，不用降画质或换相机角度掩盖差异。

### 夜间校验：缺失的一小节

从卧室电脑按 E → Y → Enter。先找停摆的床头钟，再循声音检查厨房、恢复应急电，最后在客厅补全那段录音。旧的追逐、回声惩罚与失败回档已移出正常路线；本篇依靠定向声、音乐与环境气氛，同时提供文字线索。不用耳机也能解谜，Esc 随时离开，不改变日间状态。

日常交互同时更新：拿取时以物件实际碰撞体判断净空，F 放置会检查支撑；柜门碰到玩家或松动物件会停下并退开。沙发从正面近处入座，避免从靠背穿入。专用检查可运行 `pwsh -NoProfile -File tools/check_render.ps1 -Suite furniture`，夜间剧情和日常兼容性跑 `-Suite life`。

### 手部、穿衣镜与光学工坊

- 拖被时手从布面上方接近，调整肩肘与衣袖，镜面擦拭使用贴近镜面而不穿过玻璃的手势。
- 精致档近看穿衣镜时，不把上一帧的倒影混到当前画面。光学工坊换灯或切渲染方式时，保留稳定预览，待新画面收敛后一次更新；留样功能不变。
- 保留当前 Rocketbox 居民的身份和动画，重做可见的头发轮廓、皮肤与服装材质，顶灯打开时的近景反射也随房间变化。

### 电脑、被子与林溪入口

- **电脑屏幕**：按 E 坐到桌边操作电脑，近看屏幕改走清晰显示，按 F2 可放大。起身后恢复普通渲染，不需要提高全局画质。
- **拖拽被子**：降低布面过度翻折与织纹闪烁，保留滚轮前后移动、斜拉、松手落下与铺床。
- **林溪小径**：前院入口和林间返回点换为石座路灯。靠近时有少量微光，按 E 触发短渐暗和淡入，林溪内也可按 Esc 返回。关闭头部动效时省略粒子。脚下的干松针和碎屑使用 Poly Haven 的 [Forest Ground 03](https://polyhaven.com/a/forrest_ground_03) 扫描纹理，许可随项目提供。

- 林溪采用 [Pine Tree 01](https://polyhaven.com/a/pine_tree_01) 的松枝与树皮素材，以及有许可的旧木板贴图，不引入整棵超高面数树。溪水使用场景光和天空高光，浅水可读到河床，深水颜色更沉；瀑布与桥边泡沫仍可在实时游戏里复测。
- 卧室和厨房分别校准木地板、台面、釉砖、金属反光和真实窗光，保留原交互与房间布局。
- 在电脑中按 **N** 打开《夜班渡口》，出航后按 **C** 切换驾驶台视角，按 **L** 开关驾驶台仪表灯。目标泊位的引导灯在实景中随航段切换。

## 1.11.0：客厅窗边与林溪小径样段

- **客厅窗边**：校准木地板的镜面高光、皮革暗部和窗边布光。保留现有沙发、家具位置和交互；这轮不是整套屋子的美术重制。
- **林溪小径**：从住宅出前门沿庭院石板路走，尽头矮墙附近找嵌有铜徽的「林溪小径」引路灯，准星对准按 **E**。可以实际走到溪边、木桥与木屋外。按 **Esc** 或对准返回引路灯按 **E** 回到原来的庭院位置。森林样段不写入住宅坐标，不替代院子或种花玩法。
- **美术资源**：使用 [Forest Ground 04](https://polyhaven.com/a/forest_ground_04) 的地表颜色与法线，以及 [Rock Moss Set 01](https://polyhaven.com/a/rock_moss_set_01) 的溪岸扫描岩石，两者均为 Poly Haven CC0。参考的林溪社区渲染不是随贴图附带的游戏地图；本地场景为独立搭建。

本地验证：

```powershell
pwsh -NoProfile -File tools/check_render.ps1 -Suite lounge
pwsh -NoProfile -File tools/check_render.ps1 -Suite forest
```

## 1.10.0：能种能赏的庭院

- **花圃**：从住宅出前门，沿石板路走到院子尽头，找矮墙边的木牌和三只陶盆。对着空盆按 **R** 选金盏花、蓝亚麻或白雏菊，按 **E** 播种；据此会出现新的 F6 操作提示。
- **浇水与插花**：浇水壶在卧室移门外，按 **E** 拿取。一手持壶时，对着厨房水槽按 **F** 接水，到花盆前按 **F** 浇水；连下约 7 秒的雨也会浸湿露天花盆。发芽后继续游玩或睡觉换时段都能推进生长。花开后可留在盆里，或剪一枝放入旁边的花瓶，再播下一轮。花不会因不照看而枯死，进度和插花种类会保存。
- **庭院细节**：增加不同的树冠轮廓、分层蕨叶、莎草和灌木，枝叶按各自的根部和叶尖摆动。旧花坛的石质平面改为石边围住的落叶土，雨天会变深，使用 [Forest Ground 01（Poly Haven，CC0）](https://polyhaven.com/a/forrest_ground_01) 的压缩贴图。
- **小动物**：晴天留心长凳和墙头，麻雀会停落、张望，走近会飞走；铜色小蝶会在石边停顿后再次起飞。白天条件适合时才出现，不影响室内观鸟档案。

本地回归：

```powershell
pwsh -NoProfile -File tools/check_render.ps1 -Suite garden
pwsh -NoProfile -File tools/check_render.ps1 -Suite wildlife
pwsh -NoProfile -File tools/check_render.ps1 -Suite courtyard -BotanicProof
```

## 1.9.0：归巢窗格、隔门唱机、庭院风动

- **庭院小谜题「归巢窗格」**：从住宅入户门出去，沿石板路找右侧花坛旁的三格拨盘。先对准上面的题签按 **E** 读线索位置；找到札记后，回去用 **E / R** 正拨 / 反拨，再对准窗闩按 **E** 验证。错误不会清空拨盘，进度随原存档保存。可不做，不影响做饭与主流程。
- **声音穿过门口**：播放卧室唱机，在门外同一个位置对比开关卧室门。开门仍能听到绕过门口的唱片，关门后会更轻、更闷。不影响雨声、其他音效和全局音量。
- **树枝和叶尖分别受风**：前院的树在晴天轻摆，雨天阵风更强。固定根部，对枝梢和叶尖施加不同摆幅，不增加绘制批次或外部素材。
- **游戏设置**：常用项直接显示；其余分为「画面细节」「操作与视角」「人物与环境」，每次只展开一组。在「人物与环境」里，「盘子水花」默认模拟，可即时切回经典；「人物」可选新版 Rocketbox，保存后下次启动生效。用于抓取的第一人称手没有更换。

开源参考：[Cogito 的交互组件](https://github.com/melvspacestudio/cogito)、[GigaAudio 的声遮挡](https://github.com/Stuyk/GigaAudio-Godot)、[Kiln 的加权植被风动](https://github.com/jamespadgett/kiln-godot-shaders/blob/main/shaders/3d/foliage_wind.gdshader)。本轮实现没有把这些插件或素材整个导入。

本地回归：

```powershell
pwsh -NoProfile -File tools/check_render.ps1 -Suite cipher
pwsh -NoProfile -File tools/check_render.ps1 -Suite record_transmission
pwsh -NoProfile -File tools/check_render.ps1 -Suite courtyard -WindProof
pwsh -NoProfile -File tools/check_render.ps1 -Suite water
```

## 1.8.1：人物与盘子水花

1.8.1 在 Windows 启动参数中提供可选效果；从 1.9.0 开始请在游戏设置里选择，不再需要额外入口。

```powershell
.\Windows\Afterlight.exe -- --rocketbox-resident --sph-water
```

- **人物**：采用 [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) 全身资产（MIT）。镜中人和低头看到的身体使用新模型，第一人称抓取用的手仍是原模型。
- **盘子水花**：用 [SPlisHSPlasH](https://github.com/InteractiveComputerGraphics/SPlisHSPlasH) 模拟液滴撞上游戏里的实际盘面。运行时播放 22 条采样轨迹，不需要安装流体库。厨房水槽里有盘子且龙头打开才生效；不影响空水槽、淋浴和下雨。
- **复现烘焙**：`python tools/bake_plate_spray.py scene --work <绝对临时目录>` 导出盘子场景。用 SPlisHSPlasH **3.0.0** 的 `splash --no-gui --no-initial-pause --stopAt 0.67 --output-dir <绝对临时目录>/plate-v2 <绝对临时目录>/RoomPlateJet.json` 导出 VTK，再用 `python tools/bake_plate_spray.py compact --work <绝对临时目录>` 生成 `faucet_plate_sph.gd`。打包或运行游戏不需要这一步。

## 1.8.0：雨声、回声与帧时间

- **先稳帧，再加细节。** 新存档从光栅档开始；已有画质选项保留。混合和精致光追仍可手动选。F3 显示帧时间；遇到卡顿时按 **Shift + F3**，像平时一样走 12 秒，再到 `%APPDATA%\AfterlightRoom` 找最新的 `帧时间-*.txt`。报告只保存在本机，不自动上传。
- **水接触表面才溅开。** 水龙头开时先看到水束下落，碰到槽底或餐盘才出现水花；淋浴和前院雨滴也有各自的着地点。前院保留远景，改了近处枝叶、石缝、长凳和湿地面。
- **重雕脸与四肢。** 调整下颌、眼眶、颧骨和鼻唇网格，保留原角色骨架；走路加入对侧摆臂、承重屈膝与脚跟到脚尖的过渡。
- **夜间校验。**（历史玩法，已被上方新版替换） 卧室电脑按 E → Y → Enter。跑动积累回声，停步或按住 Shift 轻走可压低回声；后半段的追猎更紧。保留两条解锁路线和 Esc 随时退出，日间存档不受影响。

## 1.7.0：走到门外

- **东侧院子。** 从卧室穿过木移门到客厅，在靠厨房的东墙找出户门，靠近对准按 E。沿石路走到信箱，再按 E 取明信片；可原路走回。F1 地图第 22 个点能标记门，F6 在院子里提示方向。院子和住宅是同一个可步行场景，不是窗外背景。
- **浴室镜子。** 矩形浴室镜和卧室拱镜现在共用一套实时反射。浴室不需要切入照镜模式；开镜前灯，直接站到镜子前就能看见人物和身后墙面。
- **手与脚。** 缩小走路时不自然的脚距和外八；拿起、转动和放下物件时优先保持稳定接触。原有舒适设置保留。

## 1.6.1：镜前、窗外和电脑街机

- **早餐不再卡在 5/7。** 盛盘时白瓷盘回到岛台空位。备餐结束后，砧板不会挡住餐盘提示；旧存档中陷进砧板的早餐盘会在读档时回到岛台，不重置进度。
- **脉冲方阵。** 在卧室电脑前按 E，桌面按 M 或点击游戏卡片，Enter 开始。WASD 移动，方向键或鼠标左键发射脉冲，Shift 冲刺，P 暂停。撑过五波几何机器人即可结算；Backspace 回电脑桌面，Esc 回房间。个人最高分保存在本机，不影响居家存档。
- **镜前和窗外。** 镜前交互重新对齐站位，调整逆光下的人物可见度；玻璃门外保留远景，补上可随视点移动的庭院近景和绿植层次。
- **体积。** 针对占用较大的室内贴图调整打包压缩，保留原纹理尺寸和光追选项。相同构建环境下，Windows 可执行文件从约 542 MiB 降为 494 MiB，核验过的标准 ZIP 从约 433 MiB 降为 382 MiB。

## 1.6.0：公寓的两面

- **第一次到家。** 按 F1，再按 T 打开可选游览。沿卧室木门、客厅、厨房和阳台自由走动，不锁路线。
- **修收音机。** 从客厅茶几拿到松脱的调频钮，带到电视柜旁按 F 装回。E 开关、R 调频，玻璃刻度与声音会随收到的信号变化；修复和频段状态保留在存档。
- **开局画质。** 新存档默认使用混合光追，无法使用光追时退回光栅；旧存档保留自己的画质设置。精致档仍可手动开启。
- **雨天的阳台。** 雨点落在木板上后有短暂的水纹，靠外侧和遮蔽处的落点不同；晴天关闭整层绘制。
- **夜间校验第二幕。**（历史玩法，已被上方新版替换） 进入方式不变：在卧室电脑前按 E → Y → Enter。客厅之后出现路线选择；不剧透解法。Esc 随时退出，日间存档与恐怖场景隔离。

## 1.5.2：走出卧室、夜间断电

- **全屋怎么玩。** 从卧室穿过木移门，左侧去厨房和浴室，客厅玻璃门通阳台。F1 默认打开全屋图，可以点第 21 个位置标记卧室木移门；切换按钮仍可查看卧室详图。
- **给阳台香草浇水。** 木移门外的矮架上有一只小壶。E 拿壶，在厨房对准水槽按 F 接水；持壶时仍可按 E 推开阳台玻璃门。对准阳台左侧香草盆按 F 浇水，土变深后带回木架归位。照料和壶里余水随存档保留。
- **夜间校验。**（历史玩法，已被上方新版替换） 卧室电脑前按 E，Y 打开说明，Enter 自愿进入。这里的灯会真的断掉，影子会靠近；手电照住它只能争取时间，过热就先关灯。掉回卧室可以从检查点继续，Esc 随时退出。夜间状态与日常存档隔离。
- **实际材质和手写。** 羊毛毯去掉油亮高光，釉砖和拉丝金属使用不同的表面细节，窗光和室内灯光冷暖分开。F1、F6、F7 牛皮纸使用随游戏附带的中文手写毛笔字。
- 开发验收：`-Suite look` 同机位检查客厅与厨房，`-Suite herb` 验证跨房间照料，`-Suite life` 覆盖生活交互与夜间校验。当前扩充的是可走通的原户型，不是另建一套大型地图。

## 本机 1.5 版：在屋里慢慢待一会儿

原工程和 Windows 入口不变：`Windows/Afterlight.exe`。本机更新，不是 GitHub 发行。

- 右上角操作指南按当前状态显示下一步；F6 收起。早餐从取蛋到洗净盘子有七步。
- 在水槽左侧找木质手摇磨豆器。E 倒豆，按住鼠标左键向右拖动曲柄，松手可续磨。磨完按 E 拉开粉屉，再按 E 收起咖啡粉；下次在滤杯备粉时优先用一份现磨粉。
- F7 打开居家手记，N 开始。吃早餐、喝茶或手冲咖啡、洗盘会自动记入 0/3 至 3/3，可按任意顺序完成。没有倒计时或惩罚。
- 卧室和住宅模型先后台读取、就绪后分段布置，再放开控制。仍然是一套相连的住宅，不是在走过门时卸载房间。
- 客厅按昼夜同机位检查：压低皮面最亮的反光，灯罩随落地灯透暖光；人物调整眼周、鬓角和镜前站姿，骨骼与多边形数保持不变。

制作参考：[Blender Studio：写实人物基础网格](https://studio.blender.org/training/realistic-human-research/use-of-base-meshes/) 与[眼睑绑定](https://studio.blender.org/training/facial-rigging/eyelids-ribbon-mesh/)、[Godot GI 示例](https://store.godotengine.org/asset/godot-foundation/global-illumination-demo/)、[后台资源读取](https://docs.godotengine.org/en/stable/tutorials/io/background_loading.html)和[分辨率缩放](https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html)。参考方法，不复制角色或场景资产。

F3 可看内部渲染尺寸与帧时间。做重复对比时，可在项目根执行 `pwsh -File tools/check_render.ps1 -Suite house -FixedScale 0.65`，锁定内部渲染比例，避免因动态分辨率变化误判。普通游玩保持自动调节。


## 1.5.1：纸上手记与新的生活互动

- **牛皮纸界面。** F6 操作指南、F7 居家手记、F1 平面图和路标使用暖纸、近黑笔墨与不规则纸边。F1 全屋图的第 17 号可标记磨豆器。
- **冰箱与手冲。** E 开冰箱，瞄准上层纸盒 E 取出，F 可放在台面或放回可承托的搁板，保留中层取蛋。在滤杯前 E 优先用现磨粉，R 用预磨粉并保留现磨库存；喝下后住户簿记录实际粉源。
- **卧室与浴室。** E 仍可快速铺床；松开两侧床头被角前拉到位，才能手动铺平，单角进度可存。浴室用 E 坐下/起身（Esc 也可起身）、按水箱按钮冲水、面盆洗手；离开即关水。
- **布置茶几。** 走近客厅茶几按 B，1–3 选小物，方向键挪动，R 旋转，Enter 放置，Z 撤销，Esc 退出。红色预览表示越出桌沿或与已有物品相交。放下的是具有体积的实体；先限制在桌面，不允许改墙、堵门或写脚本。
- **夜间校验。**（历史玩法，已被上方新版替换） 卧室电脑按 E 入座，Y 打开说明，Enter 自选进入。共有卧室、厨房和客厅三处线索，用 F 开关手电，走近编号按 E；找齐后回电脑结案，Esc 随时退出。夜间运行在独立世界，不改现实住宅存档。无战斗、无频闪。
- **人物动作。** 人物起停和转向使用实际位移驱动，舒适模式保持可用；镜前双眼对准同一点，纸盒有自己的抓点，手腕转动不脱离该抓点。

后续不同场景可沿用独立存档/模组边界：先做可出门送信的雨夜走廊（声音、路径与观察），再做窗边修物台（定位、装配与材料选择）。现版包含同户型夜间模式和茶几布置，不包含新的大型地图或全屋建筑编辑器。


## 在家过一天

- **煎一份早餐。** 在冰箱搁板取蛋，到岛台打蛋，调炉火、翻面、装盘。可以端着早餐穿过客厅，到阳台桌边按 T 坐下。吃完把盘子送回水槽，开水洗净。
- **手冲咖啡，烤一只梨。** 注水的位置、温度、闷蒸时间和总水量都会影响手冲记录。果碗里的梨可以直接吃，也可以放到烤盘上，设定炉温和时间，取出后品尝。
- **在沙发看电视。** 可以看天气和时钟，也可以播放自己的相册。观影时按 L 切换灯光，再按一次恢复之前的照明。去卧室打开电脑，按 H 进入住户簿，记录两套灯光并查看烹饪记录。
- **试着只开一盏灯。** 卧室顶灯、落地灯、厨房吊灯、橱下灯、浴室镜灯各有独立开关。对准开关按 E 开关、R 调亮度。按 F4 可读取准星处的场景线性亮度，Shift + F4 设参照，移动或换灯后读相差几档。阳台另有一盏可以点亮的提灯。

## 刚搬进来的十分钟

1. **先去窗前。** 抓住窗帘的黄铜环左右拖，停在想要的位置。对准较短的珠链，按住左键上下牵动，滚轮调叶片角度。两幅窗帘、百叶升降和叶片俯仰可以分别调整。打开上悬窗，留意声音和布边的变化。
2. **床铺留给自己的手。** E 铺被或掀被。按住左键抓一处被面，移动鼠标牵动，滚轮调远近，松手看被角落在哪里。花布靠枕可以抱起来，按住 G 揉松，按住左键蓄力再抛。R 躺下休息，也可以到床头拨闹钟，让它在指定分钟叫醒你。
3. **捡第一封信。** 看向门上的信篮，按 E。闻岚想知道七号房的窗子现在是什么样。按 P 举相机，找一个自己喜欢的位置，F 拍下窗景。回到信篮挑附件、写回信，按住 E 把它推过信槽。下一封要等睡醒后再来取。
4. **找个地方坐。** 窗边茶席可以点火、投茶、冲泡、滤汤、斟杯。把杯子端到皮椅旁按 T 坐下，R 啜饮。出水时壶嘴的位置、等待的时间和水温都会影响这一杯。也可以任由时间经过，听一面唱片。

WASD 行走，鼠标环顾，Shift 快走，C 降低视点。E 操作准星所指的物件，拿着东西时 F 可放稳在近处的平面。P 是相机，J 是光影手记，H 收起常驻提示，F3 查看帧时间，F11 切换全屏。Esc 从当前物件逐层退回，暂停菜单里有「退出」。

## 值得慢慢做的事

- **经营一间私人暗房。** 书桌抽屉、唱片套和靛蓝速写本藏着三张底片。到放大机前选择一张，调焦，打试条，决定曝光秒数，再局部加光或遮光。相纸在药液里显影，定影后才可晾起。自己的相机底片也可以走这道工序。电脑桌面按 F 可以编排展册，配上自己录的室内声。
- **冲一卷真正拍过的胶片。** 放大机旁有一只滨岸冲洗罐。E 靠近，1～3 选 ISO 100、400 或 800，再按 E 装卷。相机里 F 曝光，X 过片，Y 准备同一格的第二次曝光，U 回卷。每卷最多六格，中途也能冲。回到罐边选浴温，E 显影，按住 G 或拖动罐身翻转。E 停显并定影。J 可以翻看这次得到的正负片，双击某格直接装上放大机。实际接触印样有 1958 × 1144 像素。
- **自己造船，再开它出港。** 对准书架上的青鳞号按 E。桌面滑台会送来六个不同的部件。拖动部件，Q / E 旋转，滚轮升降，Tab 切换俯视，方向键微调。对准定位销后按住空格压合。涂装和未完工的步骤都会保留。成船会出现在房内电脑的《夜班渡口》里。
- **用屋里的电脑。** 坐到屏幕前按 F2 放大显示。N 打开渡口航线表，W / S 调车钟，A / D 掌舵，M 看海图，空格减速、系缆。航行中按 C 可以登上露天驾驶台，Q / E 向两舷瞭望。木舵、罗盘与车钟手柄会跟着船体和控制动作走。三条航线的泊位、时段和潮流各异，完成航次后桌边会留下可拿起来读的船票。Enter 从桌面打开三关光路谜题《余光》，V 剪辑磁带，O 打开光学工坊。
- **留下窗外的访客。** 白天，对准高窗边的黄铜漏斗按 E 添粟，等树上的麻雀落到窗外的瓷碟。镜头里能分别记录停栖、啄食和展翼。关上的布帘会挡住观察。去门边拿上录音机，V 开始及结束录音。对准漏斗按 T 可以翻自己的观察簿、看原片和听实录。
- **把房间的声音寄走。** 唱机可以换面、落针、选音槽，33 与 45 转会改变真实播放速度。窗外、茶席、脚步、唱片与闹铃经房间总线进入磁带，每段最长 24 秒。三封远灯岛来信分别需要照片、声音和品茶手记，最后收到的折页会留在信篮。
- **照照镜子。** 走近拱镜能看到自己的衣着、身后的家具与动作。R 哈一口气，按住左键在凝结的水汽上写，G 擦净。床头双铃钟、房内电脑和院子天光跟随同一个时钟。设置里可选择定格、实时、8 倍或 40 倍时间。

## 用房间学光追、摄影与建模

**给同一块灰卡布两次光。** 对准折臂工作灯按 T。拖动灯臂、调灯罩角度，F 改亮度，R 改色温。M 测桌上的 18% 灰卡，C 记下参照值，Z 看表针。测光器从色调映射之前的 HDR 缓冲连续取四帧。把照明改动一档，观察读数实际变化多少。电脑的光学工坊还能看模型三角网格，调材质粗糙度与金属度，用相同机位比较光栅、混合光追和路径追踪。

**拍一张能在 Blender 里重新曝光的照片。** 相机滚轮调 16–95 mm 焦距，Tab 改 f/2–f/22 光圈，方括号以 ⅓ 档调曝光补偿，M 锁焦，Shift 加滚轮手动对焦，B 换感色。即时摄影时按 T 接上数字后背，再按 F。JPEG 保存取景效果和 Exif，同时在相册的 `linear` 子目录写出线性 RGB、每通道 32 位浮点的 OpenEXR。J 打开原片，按 R 进入曝光台，可调 ±8 EV、切换显示曲线和高光斑马线。EXR 可在 Blender 的图像编辑器或合成器中继续使用。胶片模式里 L 可以切回即时摄影。[OpenEXR 文件布局](https://openexr.com/en/latest/OpenEXRFileLayout.html)

**光照与性能。** Windows 版使用 Faster-Godot 的 Vulkan Forward+ 渲染器和 Jolt 物理。精致档使用实时完整路径模式和时域清理，静止时更多利用深度匹配的历史帧；混合光追可使用 FSR 2，精致档避开会放大路径采样噪声的 FSR 2，改用 TAA 和空间重建。动态内部分辨率随实际 GPU 帧时间调节。设置里还提供混合光追档、静止参考路径档和光栅档。F3 可看实际渲染尺寸、CPU / GPU 耗时及帧时间中位数和 P95。照片使用独立采样视口。[引擎源码](https://github.com/vorvek/Faster-Godot)

## 在 Blender 打开整套住宅

从[发行页](https://github.com/ckdavid233/Room/releases/tag/v1.3.0) 下载 **Home07.blend**，用 Blender 4.5 LTS 或兼容版本打开。纹理与院落 HDRI 已打包，可直接编辑卧室、客厅、厨房、卫浴和阳台的网格与材质，按 F12 用 Cycles 渲染。**Room07.blend** 是保留的独立卧室工程。

拖动时间线到第 **1、120、230、300 帧**，依次看晨光、午后、日落和夜灯。四个时间书签同时驱动太阳方向、光色、天空强度与枕边灯。机位集合里还放着布面和书桌的近景相机。电脑在这份静态学习工程中关屏，游戏里的电脑和实时玩法由下面的 Godot 工程驱动。改动原生房间布置后，运行 `pwsh -File tools/build_study.ps1` 可以重新生成整屋工程。

## 单件模型和原生工程

Blender 工程在 [artwork](artwork/)。可从 [折臂灯](artwork/lighting/ArchitectLamp.blend) 学习连杆和线缆，从 [双铃钟](artwork/clock/Nagisa07.blend) 看指针轴心，从 [软靠枕](artwork/bedding/SelvedgeCushion.blend) 看抓握形态。想拆解整件互动道具，打开 [青鳞号](artwork/boatyard/AoiLaunch.blend)、[唱机](artwork/turntable/ChoseiSW33.blend)、[滨岸冲洗罐](artwork/film/EstuaryTank.blend)、[窗外树麻雀](artwork/courtyard/TreeSparrow.blend) 或 [放大机](artwork/darkroom/Enlarger.blend)。房间主体是 [标准 glTF 模型](native/assets/room.glb)，其节点名、原点与形态键参与游戏交互。

[原生工程](native/project.godot) 以 [room.gd](native/room.gd) 为入口。[render_budget.gd](native/render_budget.gd) 控制动态分辨率，[film_gate.gd](native/film_gate.gd) 积分成片，[raw_gate.gd](native/camera/raw_gate.gd) 读取场景线性光照。[光学工坊](native/optics/workbench.gd)、[胶卷](native/silver/rolls.gd)、[船坞](native/boatyard/slipway.gd) 和 [日照](native/clock/daylight.gd) 均可分开研究。从头生成部分老家具时，`src/` 下的 JavaScript 和 Three.js 只承担离线建模和 glTF 导出。原生游戏运行时无需浏览器或 Node。

## 存档与复现

- 存档位置为 `%APPDATA%/AfterlightRoom`。房间用临时文件替换正式存档，并保留上一份备份。`photos` 是相册，`photos/linear` 是数字后背原片，`rolls` 保存胶卷、单张底片和接触印样，`tapes` 保存实际 WAV，`darkroom` 保存放大机印相，`post` 保存寄出的附件与折页。录音机只接游戏的声音总线。
- 重新打包时，在项目根目录执行 `python tools/get_engine.py`，再运行 `pwsh -File tools/build.ps1`。下载脚本校验 SHA-256，使用与项目匹配的 Faster-Godot 4.6.4 发行包和模板。编辑器在 `%LOCALAPPDATA%/AfterlightTools/FasterGodot-4.6.4/`。导入 `native/project.godot`，按 F5 运行。
- 人物工程 `artwork/mirror/Resident.blend` 带正面、侧面和全身机位，以及 Cycles 发丝。原生游戏使用带骨骼的 GLB 和近镜分层发片。原创设定图、提示词和基于正面与四分之三侧面的关键点拟合数据位于同一目录。`tools/prepare_resident.py` 从已有拟合数据生成网格和贴图。重做拟合时，先设 `AFTERLIGHT_UNFITTED_HEAD` 生成中性基准网格，再用 `tools/calibrate_resident_head.py` 渲染基准照片，最后运行 `tools/fit_resident_head.py`。
- 新版的手、住户与沙发软装可在 `artwork/hand`、`artwork/mirror` 和 `artwork/living` 打开。沙发搭毯的底面按皮沙发扫描网格取样，`tools/model_lounge_textiles.py` 可用 Blender 后台模式重新导出。安静的镜面按需刷新，走动和擦雾时提高更新频率。`-Suite embodiment` 检查身体和端杯，`-Suite mirror` 检查光学投影、移动刷新和擦拭接触。
- `pwsh -File tools/check_render.ps1 -Suite all` 检查基础游玩、原生渲染和主要物理互动。整屋回归可用 `-Suite house`、`circuits`、`resident` 和 `resolve`，分别覆盖动线与做饭、五路开关及 HDR 测光、烤箱与咖啡、时域降噪。卧室专项可使用 `-Suite visitor`、`raw`、`silver`、`harbour`、`mirror`、`light` 等。`-Suite restart` 会开关两个独立进程，并从备份里找回未冲洗的胶卷。检查程序在独立 Windows 桌面静音运行，使用临时存档，完成后自动退出。引擎、扫描素材和人物资产的出处与许可在 [Windows/Licenses](Windows/Licenses/)。
