// Pawmi 后端服务入口：Gin HTTP + 节日惊喜定时扫描 + 存储切换（内存/PostgreSQL）。
//
// 运行：go run ./cmd/server        （默认 :8080）
// 配置（环境变量，或 backend-go/.env 文件，二者优先级 environmental > .env）：
//   DATABASE_URL           PostgreSQL 连接串，配置后启用 PG 存储（见 .env.example）；为空用内存存储
//   PORT                   监听端口（默认 8080）
//   JWT_SECRET             Token 签名密钥（生产必须修改）
//   ADMIN_USERNAME         后台账号（默认 admin）
//   ADMIN_PASSWORD         后台密码（默认 admin123，生产必须修改）
//   LLM_BASE_URL           OpenAI-compatible 接口基地址（默认 https://api.openai.com/v1）
//   LLM_API_KEY            模型 API Key；为空时启用内置演示回复（mock）。切勿把真实 Key 提交到仓库
//   LLM_MODEL              模型名（默认 gpt-4o-mini）
//   FESTIVAL_SCAN_MINUTES  节日扫描间隔分钟（默认 60）
package main

import (
	"bufio"
	"log"
	"os"
	"strconv"
	"strings"
	"time"

	"pawmi/internal/httpapi"
	"pawmi/internal/llm"
	"pawmi/internal/store"
	"pawmi/internal/store/pgstore"
)

// loadDotEnv 读取简单的 KEY=VALUE 文件补齐未设置的环境变量（不覆盖已有值）。
func loadDotEnv(path string) {
	f, err := os.Open(path)
	if err != nil {
		return
	}
	defer f.Close()
	sc := bufio.NewScanner(f)
	for sc.Scan() {
		line := strings.TrimSpace(sc.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		key, val, ok := strings.Cut(line, "=")
		if !ok {
			continue
		}
		key = strings.TrimSpace(key)
		val = strings.Trim(strings.TrimSpace(val), `"'`)
		if _, exists := os.LookupEnv(key); !exists && key != "" {
			_ = os.Setenv(key, val)
		}
	}
}

func main() {
	loadDotEnv(".env")

	var repo store.Repository
	if dsn := os.Getenv("DATABASE_URL"); strings.TrimSpace(dsn) != "" {
		pg, err := pgstore.Open(dsn)
		if err != nil {
			log.Fatalf("postgres open failed: %v", err)
		}
		defer pg.Close()
		repo = pg
		log.Printf("[storage] PostgreSQL enabled")
	} else {
		repo = store.New()
		log.Printf("[storage] in-memory (set DATABASE_URL to enable PostgreSQL)")
	}

	llmClient := llm.FromEnv()
	srv := httpapi.NewServer(repo, llmClient)

	// 节日惊喜定时扫描：按用户时区判定当日事件，event_key 幂等防重复扣费
	scanMinutes := 60
	if v := os.Getenv("FESTIVAL_SCAN_MINUTES"); v != "" {
		if n, err := strconv.Atoi(v); err == nil && n > 0 {
			scanMinutes = n
		}
	}
	go func() {
		ticker := time.NewTicker(time.Duration(scanMinutes) * time.Minute)
		defer ticker.Stop()
		for range ticker.C {
			created := repo.ScanFestivals()
			if len(created) > 0 {
				log.Printf("[festival] created %d gift(s)", len(created))
			}
		}
	}()


	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}
	log.Printf("Pawmi backend listening on :%s (llm_mock=%v)", port, llmClient.MockEnabled())
	if err := httpapi.Router(srv).Run(":" + port); err != nil {
		log.Fatalf("server exited: %v", err)
	}
}
