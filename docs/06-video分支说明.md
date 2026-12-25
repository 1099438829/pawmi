# 06 · video 分支说明（静态海报版）

## 分支定位

- `main`：3D 模型路线（GLB + model-viewer），见 PRD 第 6 节。
- `video`（本分支）：静态图片路线——宠物区域只显示生成海报图，无模型、无形变动画。

## 实现

- 组件：`flutter-app/lib/shared/widgets/pet_animated_view.dart` 的 `PetAnimatedView`（无状态），与 3D 版 `Pet3DView` 参数一致（物种/剪辑名/计数/穿戴），页面层（主页/换装/通话/AR）只换 import 与类名，技能系统、台词、积分逻辑零改动；剪辑名与计数仅保留状态语义，不再驱动画面。
- 渲染：`assets/pets/{species}.jpg`（720×720 海报）全幅覆盖显示；点触宠物只弹台词气泡并按原规则计分，长按切换睡眠状态（仅文案反馈），技能栏点击同样只给台词反馈。
- 穿戴品：按槽位以商品 emoji 静态叠加在海报对应位置（换装页选中品另有大号预览）。
- 依赖与资源：pubspec 移除 `model_viewer_plus`，仅打包 `assets/pets/`；`assets/models/` 的 GLB 文件仍保留在仓库中但不进包；`web/index.html` 的 model-viewer 组件脚本已移除。

## 演进记录

本分支曾试过"海报形变动画"（呼吸/摇摆/打滚等 Matrix4 形变 + 爱心飘出），按需求回退为纯静态海报：画面只显示生成图本身，点触仅弹台词。后续若重启 2D 动画，可直接恢复形变逻辑（剪辑名/时长接口不变），或在生成器海报绘制代码上参数化姿势逐帧出图。
