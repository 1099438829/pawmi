# Pawmi 运营后台（Vue 3）

Vue 3 + Vite + Element Plus + Pinia + Vue Router，覆盖 PRD 的 A1–A10 全部页面，接口与 `../backend-go` 一一对应；后端未启动时自动进入演示数据模式（每个页面会提示），方便离线走查。

## 启动

```bash
cd admin-web
npm install
npm run dev        # http://localhost:5173，/api 自动代理到 Go 后端 :8080
# 默认登录 admin / admin123（与后端 ADMIN_USERNAME/ADMIN_PASSWORD 一致）
```

先启动后端：`cd ../backend-go && go run ./cmd/server`

## 页面对照（PRD 第 4 节）

| 路由 | 页面 | 主要功能 |
|---|---|---|
| `/dashboard` | A1 概览 | 用户/宠物/消息/节日触发/积分发放消耗 |
| `/ai/models` | A2 模型配置 | 供应商/模型（Key 掩码）、参数配置组（温度/上下文/日上限） |
| `/ai/personas` | A3 人设库 | 新建/编辑/禁用/试聊/批量导入 JSON（CSV 走后端接口） |
| `/ai/safety` | A4 安全与审核 | 安全词分级 CRUD + 被标记对话列表 |
| `/shop/items` | A5 商品管理 | 积分价、槽位、节日限定定时上下架 |
| `/festival` | A6 节日活动 | 祝福模板、CN/HK 日历、批量导入、手动扫描验证幂等 |
| `/users` | A7 用户与宠物 | 用户/宠物表、封禁、积分流水对账 |
| `/points/rules` | A8 积分规则 | 每条规则数值与日上限即时保存 |
| `/conversations` | A9 对话抽检 | 会话展开查看、关键词筛选 |
| `/system/settings` | A10 系统设置 | 免责声明、地区危机热线、推送模板、上线检查清单 |

## 目录

```
src/
  main.ts / App.vue / router/index.ts
  stores/auth.ts        登录态（Pinia + localStorage）
  api/client.ts         axios 封装（/api/v1/admin，401 自动回登录）
  layouts/AdminLayout.vue  侧边菜单（藏青）+ 顶栏
  views/                上述 11 个页面
```
