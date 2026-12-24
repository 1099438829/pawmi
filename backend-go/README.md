# Pawmi 后端（Go）

模块化单体脚手架：Gin + 内存种子存储实现全部接口契约，替换 `internal/store` 为 PostgreSQL 实现即可上线（字段见 `../docs/03`）。

## 启动

```bash
cd backend-go
go mod tidy
go run ./cmd/server            # :8080，LLM 无 Key 时自动 mock 回复
# 配置真实模型（OpenAI-compatible，如 Gemini 兼容端点/DeepSeek/OpenAI）:
LLM_API_KEY=sk-xxx LLM_MODEL=gemini-2.5-flash LLM_BASE_URL=https://generativelanguage.googleapis.com/v1beta/openai/ go run ./cmd/server
go test ./...                  # 节日幂等/积分幂等测试
```

后台默认账号 `admin / admin123`（环境变量 `ADMIN_USERNAME/ADMIN_PASSWORD` 可改，生产必须改）。

## 结构

```
cmd/server/main.go          入口 + 节日扫描 ticker（每小时）
internal/store/             数据模型/种子/节日引擎（festival.go 含幂等与扣费）
internal/httpapi/           server.go(鉴权/路由) user.go pets.go chat.go( SSE ) shop.go admin.go
internal/llm/client.go      OpenAI-compatible 调用层 + 无Key演示回复
```

## 冒烟测试（终端）

```bash
# 登录（新用户自动得 300 欢迎分 + 每日登录分）
curl -s -X POST localhost:8080/api/v1/auth/login -H 'Content-Type: application/json' \
  -d '{"phone":"13800000000","timezone":"Asia/Shanghai","region":"CN"}'
# 以返回 token 领养宠物
curl -s -X POST localhost:8080/api/v1/pets/adopt -H "Authorization: Bearer <TOKEN>" \
  -H 'Content-Type: application/json' -d '{"species":"cat","persona_code":"cat_clingy","pet_name":"团团","birthday":"12-25"}'
# SSE 聊天（-N 禁缓冲看逐字流）
curl -sN -X POST localhost:8080/api/v1/chat/messages -H "Authorization: Bearer <TOKEN>" \
  -H 'Content-Type: application/json' -d '{"content":"今天好累"}'
# 手动触发一次节日扫描：生日设为今天时能生成礼物并只扣一次费
curl -s -X POST localhost:8080/api/v1/admin/festival/scan -H "Authorization: Bearer <ADMIN_TOKEN>"
```

## 关键实现要点

- **聊天 SSE**：`POST /chat/messages` 默认流式（`data: {"delta":...}` … `{"done":true,"points_earned":2}`），`?stream=false` 返回 JSON。系统提示词按「平台基底 → 人设 → 长期记忆 → 历史」组装（`chat.go: buildSystem`）；危机关键词走安全话术+热线且不计分，并标记消息供后台审核。
- **积分**：`points_ledger` 只增不改，`Award/TryDeduct` 以幂等键防重；聊天/互动/登录均有日上限频控。
- **节日引擎**（`store/festival.go`）：用户时区判定日期，`event_key={user}:{pet}:{type}:{date}` 唯一防重扣；余额不足生成 `gift_asset_code=none` 降级祝福；2月29日生日非闰年默认 3月1日触发。
- **存储替换路径**：`store.Store` 方法签名即仓储接口边界，换 PG 时保持签名，`seed()` 改为迁移脚本。

---

## PostgreSQL 存储（pgstore）

后端存储抽象为 `internal/store.Repository` 接口，两个实现：

- **内存实现** `internal/store`（`New()`）：零配置、重启清零，适合本机联调演示；
- **PostgreSQL 实现** `internal/store/pgstore`：按 `docs/03` 建表（`migrations/0001_init.sql`，20 张业务表 + `schema_migrations` 迁移记录表），启动时用 `go:embed` 自动执行未应用迁移，空库时复用内存版种子数据（`store.New()` 全量灌入），保证两实现同源。

### 启用 PG

```bash
cp .env.example .env        # 填 DATABASE_URL / JWT_SECRET / ADMIN_PASSWORD
# 例：DATABASE_URL=postgres://pawmi:pawmi@localhost:5432/pawmi?sslmode=disable
go run ./cmd/server
```

日志出现 `[storage] PostgreSQL enabled` 即已生效；不设 `DATABASE_URL` 时输出 `[storage] in-memory`。

### 关键设计

- `points_ledger.idempotency_key UNIQUE` + 事务行锁（`SELECT points ... FOR UPDATE`）：积分调账天然幂等、防负数；
- 节日扫描事务内先 `INSERT ... ON CONFLICT(event_key) DO NOTHING` 占位，再扣费回写礼物形态，防并发重复扣费；
- 迁移按文件名版本号排序执行并记录在 `schema_migrations`，后续新迁移命名 `NNNN_name.sql` 即可；
- `pets.user_id UNIQUE` 保证一人一只宠物（与内存实现一致）。

### 集成测试

空库准备好后用环境变量触发（未设置自动跳过，不影响普通 `go test`）：

```bash
createdb pawmi_test
PAWMI_TEST_DATABASE_URL=postgres://pawmi:pawmi@127.0.0.1:5432/pawmi_test?sslmode=disable go test ./internal/store/pgstore/ -run PG -v
```

测试覆盖：种子完整性、积分幂等、生日事件扫描扣费、二次扫描幂等、重开连接后数据落盘。

## 真实大模型联调（Gemini / OpenAI / DeepSeek / 通义）

LLM 客户端为 OpenAI-compatible 接口（`LLM_BASE_URL` + `LLM_MODEL` + `LLM_API_KEY`），在 `backend-go/.env` 配置后重启生效，`/health` 的 `llm_mock=false` 表示已切真实模型。三家示例见 `.env.example` 注释。完整链路自检脚本：`backend-go/scripts/test-llm.sh`。
