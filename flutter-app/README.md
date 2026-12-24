# Pawmi Flutter App

设计系统 + 领养流程 + 主页聊天 + 换装/商店/档案/设置/节日惊喜，全部页面已按 `../docs/01-PRD` 实现；与 `../backend-go` 接口一一对应的真实联调代码（登录、领养、SSE 聊天、积分、购买、穿搭、背景、订阅）均已写入，后端不可达时自动降级本地演示逻辑便于离线走查。

## 本地运行

```bash
cd flutter-app
flutter pub get
# 先启动 Go 后端（另一终端）: cd ../backend-go && go run ./cmd/server
# Android 模拟器（默认基地址已指向 10.0.2.2:8080）
flutter run
# iOS 模拟器 / 真机改基地址:
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8080/api/v1
```

## 目录

```
lib/
  main.dart                        入口（ProviderScope + MaterialApp.router）
  core/
    theme/app_theme.dart           设计 tokens（奶油白/藏青墨/蓝调蓝/雾莓紫渐变罩）
    models/models.dart             物种/人设/商品种子数据 + mock 回复规则
    state/app_state.dart           Riverpod 全局状态（宠物/积分/聊天/穿搭/记忆）
    network/api_client.dart        Go API + SSE 流式解析（data: 帧）
    router/app_router.dart         go_router 路由表
  features/
    onboarding/                    Welcome→选种类(Part1/3)→选性格(Part2/3)→起名(Part3/3)→Preparing
    home/                          沉浸主页聊天（点宠物互动、流式气泡、日期胶囊、免责声明）
    dressup/ shop/ profile/ settings/ gift/
  shared/widgets/
    pawmi_widgets.dart             毛玻璃胶囊/圆钮、奶油 CTA、积分胶囊、聊天气泡、宠物背景层
    pet_3d_view.dart               GLB 接入点（--dart-define=USE_3D=true 启用 model_viewer_plus）
assets/pets/*.jpg                  四物种海报兜底图（原型同款主视觉）
```

## 已知脚手架 TODO（上线前替换点）

- 登录目前用演示手机号直连，正式版接短信验证码/Apple 登录页 + Token 安全存储（`flutter_secure_storage`）。
- 3D：放入美术交付 GLB 到 `assets/models/` 并登记 pubspec assets，动画剪辑经 JS 调用切换（清单见 PRD 第 6 节）；默认海报兜底保证低端机可用。
- 礼物特效目前为 emoji+纸屑示意，正式版按后端 `gift_asset_code` 播放 Lottie/序列帧。
- 推送（FCM/APNs）、语音（二期）未接，按钮已有占位提示。
