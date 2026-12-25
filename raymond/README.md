# 雷蒙 NPC 待机静止版（当前 V2）
- V2：以红围巾主角实际 idle_00.png 为色板和描边基准，采用硬边像素、统一军蓝灰主色（#30394B）、暗轮廓（#151724）、阶梯阴影（#212534），37 色，并保留正面站姿和相同锚点。V1 正面写实素材 raymond_front.png 保留但不再引用。
- 依据最新要求，取消微动动画，使用完全正对镜头的单帧，站立持图。原生128×144透明PNG、角色高120px、脚底锚点(64,132)。
- 当前资源：raymond_front_v2.png；raymond.tscn 使用 Sprite2D，不运行任何动画。原办公室实例自动使用此版。
- F6 打开 idle_test.tscn，B切换办公室／雪街，Z切换原尺寸／3倍放大。静止版无暂停、逐帧操作。
- 以下旧版微动图集、生成脚本和预览保留作历史备份，不再被运行场景引用。

## 历史版本
# 雷蒙 NPC Idle
- 母帧: source/mother.png；角色原生 120 px 高。8 张 128×144 PNG，脚底锚点 (64,132)。
- 运行资源: raymond_idle.png（1024×144 单行）；raymond.tscn（AnimatedSprite2D，4 FPS，2 s 循环）。
- source/layers 保存拆分的前后肢体、身体、纸张、近手；build_idle.py 可重建运行图集。
- 在 train Godot 工程打开 raymond/idle_test.tscn，F6。B 切换真实办公室和街道，Z 切换 1x/3x，P 暂停，N 逐帧。
- 不包含对话、任务、战斗或自动转身。
- verify_idle.gd：通过 Godot 4.8 的 11 秒循环、8 帧、4 FPS、静态锚点测试。

- 本机 train 测试：办公室/街道原生 640×360 及 3 倍预览均实际渲染；B/Z/P/N 验收通过。办公室已实例化 raymond.tscn。
