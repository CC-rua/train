# 病亡者 · Godot 4.8

在项目根目录导入 project.godot。按 F5 进入红穗城，沿街向右走。病亡者初始脚底在 (660,288)，会自行徘徊。M 在玩家前方约 170 px 处增加一只，J 显示蓝色受击范围与红色有效攻击区。WASD 移动，1、2、3 轮换装备，按住右键精瞄，左键攻击，R 换弹，0 收起，Shift 徒手奔跑。

## 独立验收

打开 res://plague_dead/test.tscn 按 F6。默认循环展示七组动作，角色旁保留主角作比例参照。

| 按键 | 功能 |
|---|---|
| ← / → | 上一组或下一组 |
| 空格 / 句号 | 暂停或继续 / 前进一帧 |
| Q / B | 原速与四分之一速 / 雪街与暗墙 |
| F / Z / J | 镜像 / 1 倍与 3 倍 / 判定框 |
| Enter | 预览与实战切换，重置病亡者 |
| M | 实战增援 |

## 接入与参数

plague_dead.tscn 的根节点为 CharacterBody2D。场景内将主角作为同级 PlayerBody。地形使用物理层 1，街道可走区下界比脚底根低 27 px。将 plane_depth 调为 0 可使用贴地模式。主角移动声与开枪事件分别接入 footstep 和 fired。SpriteFrames 只提供图像及帧率，脚本按时间推进单次动作，按实际距离推进拖步。每 24 px 一个周期。

默认生命 3，每次武器命中扣 1。受伤进入硬直，身亡后立即移出 combat_targets。病亡者命中通过 hit_requested 请求，主角 receive_wound 记录伤口并发出 infection_check_requested。伤口计数仅供本场景验证，未实现感染概率、玩家死亡、掉落与跨场景尸体存档。

anchors.csv 与 anchors.gd 保存逐帧坐标，按头、胸、髋、掌、口、近脚、远脚排列，每项为图内 x、y。events.csv 标记事件。source 为透明源帧，根目录同名 PNG 为横排图集。preview 中的 GIF 为图集预览，左右方向分置两种背景，实际 AI 速度请在实战中检查。keyframes.png 为骨架、剪影、成图对照。

在项目根目录运行自动测试。

```
godot --headless --fixed-fps 60 --script res://plague_dead/verify.gd
godot --headless --fixed-fps 60 --script res://hero/verify_combat.gd
godot --headless --fixed-fps 60 --script res://hero/verify_controls.gd
godot --headless --fixed-fps 60 --script res://hero/verify.gd
```
