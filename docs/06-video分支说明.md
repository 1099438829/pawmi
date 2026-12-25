# 06 · video 分支说明（2D 海报动画替代 3D 模型）

## 分支定位

- `main`：3D 模型路线（GLB + model-viewer），见 PRD 第 6 节。
- `video`（本分支）：2D 动画路线——宠物画面由生成海报图直接驱动形变动画，**美术风格与生成图一模一样**（用的就是同一张海报），无 GLB、无 model-viewer 依赖，包体更小、弱设备更友好。

## 实现

- 组件：`flutter-app/lib/shared/widgets/pet_animated_view.dart` 的 `PetAnimatedView`，与 3D 版的 `Pet3DView` 参数完全一致（物种/剪辑名/计数/穿戴），页面层（主页/换装/通话/AR）只换 import 与类名，技能系统、台词、积分逻辑零改动。
- 渲染：`assets/pets/{species}.jpg`（720×720 海报）全幅铺底 + `Matrix4` 形变（平移/旋转 Z/倾斜 X/缩放），外加互动类剪辑的爱心飘出；穿戴品按槽位以商品 emoji 叠加并随形变同步移动。
- 剪辑映射：14 个剪辑名与时长与 GLB 版一一对应，`idle_breath`/`idle_tail`/`sleep` 为循环动画，其余为一次性后由页面计时回 idle；点触宠物（父级手势不再被平台视图吞掉）按原逻辑随机触发互动动画。
- 依赖与资源：pubspec 移除 `model_viewer_plus`，仅打包 `assets/pets/`；`assets/models/` 的 GLB 文件仍保留在仓库中但不进包，方便对照或切回；`web/index.html` 的 model-viewer 组件脚本已移除。

| 剪辑 | 2D 形变表现 |
| --- | --- |
| idle_breath | 纵向呼吸缩放 + 轻微浮动 |
| idle_tail | 整体小幅左右摇摆 |
| interact_nuzzle | 侧倾蹭蹭（旋转 + 横移） |
| interact_wag | 快速小幅左右摇 |
| interact_tilt | 左右歪头两次 |
| interact_roll | 整图翻滚一圈 + 上跳 |
| sleep | 后倾躺平 + 缓慢呼吸 |
| happy_jump | 上跳 + 拉伸 |
| gift_present | 弹跳脉冲 + 轻摇 |
| eat_cake | 点头（绕 X 轴俯仰） |
| wave_hello | 左右招手摇摆 |
| happy_dance | 三拍蹦跳 + 摇摆 |
| play_pounce | 前扑放大（向镜头扑） |
| stretch | 纵向拉长伸懒腰 |

## 后续可选增强

若需要更接近"逐帧动画"的表现，可在生成器 `tools/generate_pet_models.py` 的海报绘制代码基础上参数化姿势（头/耳/手臂位置、闭眼状态等），按剪辑逐帧导出帧序列，再由本组件切换帧播放；形变动画接口（剪辑名/时长）保持不变即可平滑替换。
