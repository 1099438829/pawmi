-- Pawmi 帕米 · PostgreSQL 初始 schema（对应 docs/03-后台字段表与接口清单）
-- 约定：主键 BIGSERIAL，时间 TIMESTAMPTZ 默认 now()，积分全为整数。
-- 金额/温度说明：temperature 与 top_p 用 DOUBLE PRECISION，便于驱动扫描

-- ============ 用户与宠物 ============
CREATE TABLE users (
    id            BIGSERIAL PRIMARY KEY,
    phone         TEXT UNIQUE,
    nickname      TEXT NOT NULL DEFAULT '',
    birthday      CHAR(5),
    timezone      TEXT NOT NULL DEFAULT 'Asia/Shanghai',
    region        TEXT NOT NULL DEFAULT 'CN',
    points        INT  NOT NULL DEFAULT 0 CHECK (points >= 0),
    memory_optin  BOOL NOT NULL DEFAULT TRUE,
    status        TEXT NOT NULL DEFAULT 'active',
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE pets (
    id              BIGSERIAL PRIMARY KEY,
    user_id         BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    species         TEXT NOT NULL,
    name            TEXT NOT NULL,
    persona_code    TEXT NOT NULL,
    owner_nickname  TEXT NOT NULL DEFAULT '',
    adopted_date    CHAR(5),
    outfit          JSONB NOT NULL DEFAULT '{}'::jsonb,
    background      TEXT NOT NULL DEFAULT 'bluehour',
    interactions    INT NOT NULL DEFAULT 0,
    chat_count      INT NOT NULL DEFAULT 0,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX pets_user_id_uidx ON pets(user_id);

CREATE TABLE pet_personas (
    id                 BIGSERIAL PRIMARY KEY,
    persona_code       TEXT NOT NULL UNIQUE,
    name               TEXT NOT NULL,
    tagline            TEXT NOT NULL DEFAULT '',
    example            TEXT NOT NULL DEFAULT '',
    species            TEXT NOT NULL,
    prompt_text        TEXT NOT NULL DEFAULT '',
    temperature        DOUBLE PRECISION NOT NULL DEFAULT 0.8,
    max_output_tokens  INT NOT NULL DEFAULT 220,
    is_default         BOOL NOT NULL DEFAULT FALSE,
    enabled            BOOL NOT NULL DEFAULT TRUE,
    fallback_greeting  TEXT NOT NULL DEFAULT ''
);
CREATE INDEX pet_personas_species_idx ON pet_personas(species, enabled, is_default);

-- ============ AI 配置 ============
CREATE TABLE ai_models (
    id              BIGSERIAL PRIMARY KEY,
    provider        TEXT NOT NULL,
    model_name      TEXT NOT NULL,
    base_url        TEXT NOT NULL DEFAULT '',
    api_key_masked  TEXT NOT NULL DEFAULT '',
    enabled         BOOL NOT NULL DEFAULT TRUE,
    is_default      BOOL NOT NULL DEFAULT FALSE
);

CREATE TABLE ai_configs (
    id               BIGSERIAL PRIMARY KEY,
    name             TEXT NOT NULL,
    model_id         BIGINT REFERENCES ai_models(id),
    temperature      DOUBLE PRECISION NOT NULL DEFAULT 0.8,
    top_p            DOUBLE PRECISION NOT NULL DEFAULT 0.9,
    max_output_tokens INT NOT NULL DEFAULT 220,
    context_turns    INT NOT NULL DEFAULT 20,
    stream_enabled   BOOL NOT NULL DEFAULT TRUE,
    daily_chat_limit INT NOT NULL DEFAULT 200,
    enabled          BOOL NOT NULL DEFAULT TRUE,
    is_default       BOOL NOT NULL DEFAULT FALSE
);

-- ============ 对话与记忆 ============
CREATE TABLE conversations (
    id         BIGSERIAL PRIMARY KEY,
    user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    pet_id     BIGINT NOT NULL REFERENCES pets(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX conversations_user_pet_idx ON conversations(user_id, pet_id);

CREATE TABLE messages (
    id              BIGSERIAL PRIMARY KEY,
    conversation_id BIGINT NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    role            TEXT NOT NULL,
    content         TEXT NOT NULL,
    flagged         BOOL NOT NULL DEFAULT FALSE,
    crisis          BOOL NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX messages_conv_idx ON messages(conversation_id, id);
CREATE INDEX messages_flagged_idx ON messages(flagged) WHERE flagged;

CREATE TABLE memories (
    id                 BIGSERIAL PRIMARY KEY,
    user_id            BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    pet_id             BIGINT REFERENCES pets(id) ON DELETE SET NULL,
    type               TEXT NOT NULL,
    content            TEXT NOT NULL,
    importance         INT NOT NULL DEFAULT 3,
    source_message_id  BIGINT REFERENCES messages(id) ON DELETE SET NULL,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX memories_user_idx ON memories(user_id, id);

-- ============ 商店与积分 ============
CREATE TABLE shop_items (
    id             BIGSERIAL PRIMARY KEY,
    item_code      TEXT NOT NULL UNIQUE,
    name           TEXT NOT NULL,
    category       TEXT NOT NULL,
    slot           TEXT NOT NULL,
    price_points   INT NOT NULL CHECK (price_points >= 0),
    is_limited     BOOL NOT NULL DEFAULT FALSE,
    on_sale_at     TIMESTAMPTZ,
    off_sale_at    TIMESTAMPTZ,
    enabled        BOOL NOT NULL DEFAULT TRUE,
    emoji          TEXT NOT NULL DEFAULT '',
    asset_url      TEXT NOT NULL DEFAULT ''
);

CREATE TABLE user_inventory (
    user_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    item_id     BIGINT NOT NULL REFERENCES shop_items(id) ON DELETE CASCADE,
    acquired_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, item_id)
);

CREATE TABLE point_rules (
    rule_code     TEXT PRIMARY KEY,
    name          TEXT NOT NULL,
    points_value  INT NOT NULL DEFAULT 0,
    daily_limit   INT NOT NULL DEFAULT 0,
    enabled       BOOL NOT NULL DEFAULT TRUE
);

CREATE TABLE points_ledger (
    id               BIGSERIAL PRIMARY KEY,
    user_id          BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    delta            INT NOT NULL,
    balance_after    INT NOT NULL,
    biz_type         TEXT NOT NULL,
    biz_id           TEXT NOT NULL DEFAULT '',
    idempotency_key  TEXT UNIQUE,
    remark           TEXT NOT NULL DEFAULT '',
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX points_ledger_user_time_idx ON points_ledger(user_id, created_at);
CREATE INDEX points_ledger_biz_idx ON points_ledger(biz_type, created_at);

-- ============ 纪念日与节日 ============
CREATE TABLE anniversaries (
    id               BIGSERIAL PRIMARY KEY,
    user_id          BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    type             TEXT NOT NULL,
    name             TEXT NOT NULL,
    month_day        CHAR(5) NOT NULL,
    repeat_rule      TEXT NOT NULL DEFAULT 'yearly',
    festival_enabled BOOL NOT NULL DEFAULT TRUE,
    unit_price       INT NOT NULL DEFAULT 200
);
CREATE INDEX anniversaries_user_idx ON anniversaries(user_id, month_day);

CREATE TABLE festival_subscriptions (
    user_id             BIGINT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    birthday_enabled    BOOL NOT NULL DEFAULT FALSE,
    anniversary_enabled BOOL NOT NULL DEFAULT FALSE,
    holiday_enabled     BOOL NOT NULL DEFAULT FALSE,
    birthday_price      INT NOT NULL DEFAULT 300,
    anniversary_price   INT NOT NULL DEFAULT 200,
    holiday_price       INT NOT NULL DEFAULT 150
);

CREATE TABLE holiday_calendar (
    id      BIGSERIAL PRIMARY KEY,
    region  TEXT NOT NULL,
    date    DATE NOT NULL,
    name    TEXT NOT NULL,
    enabled BOOL NOT NULL DEFAULT TRUE,
    UNIQUE (region, date)
);

CREATE TABLE festival_templates (
    id              BIGSERIAL PRIMARY KEY,
    event_type      TEXT NOT NULL,
    holiday_name    TEXT NOT NULL DEFAULT '',
    gift_asset_code TEXT NOT NULL DEFAULT '',
    price_points    INT NOT NULL DEFAULT 0,
    prompt_append   TEXT NOT NULL DEFAULT '',
    fallback_text   TEXT NOT NULL DEFAULT ''
);

CREATE TABLE gift_instances (
    id               BIGSERIAL PRIMARY KEY,
    event_key        TEXT NOT NULL UNIQUE,
    user_id          BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    pet_id           BIGINT NOT NULL REFERENCES pets(id) ON DELETE CASCADE,
    event_type       TEXT NOT NULL,
    event_date       DATE NOT NULL,
    gift_asset_code  TEXT NOT NULL DEFAULT '',
    blessing_text    TEXT NOT NULL DEFAULT '',
    charged          BOOL NOT NULL DEFAULT FALSE,
    push_status      TEXT NOT NULL DEFAULT 'pending',
    is_read          BOOL NOT NULL DEFAULT FALSE,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX gift_instances_user_idx ON gift_instances(user_id, event_date);

-- ============ 安全/系统/后台 ============
CREATE TABLE safety_words (
    id          BIGSERIAL PRIMARY KEY,
    word        TEXT NOT NULL,
    level       TEXT NOT NULL DEFAULT 'warn',
    replacement TEXT NOT NULL DEFAULT '',
    enabled     BOOL NOT NULL DEFAULT TRUE
);

CREATE TABLE system_settings (
    id                      INT PRIMARY KEY CHECK (id = 1),
    disclaimer              TEXT NOT NULL DEFAULT '',
    crisis_hotline_hk       TEXT NOT NULL DEFAULT '',
    crisis_hotline_cn       TEXT NOT NULL DEFAULT '',
    crisis_hotline_other    TEXT NOT NULL DEFAULT '',
    push_birthday_template  TEXT NOT NULL DEFAULT ''
);

CREATE TABLE admin_users (
    id            BIGSERIAL PRIMARY KEY,
    username      TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL DEFAULT '',
    role          TEXT NOT NULL DEFAULT 'admin',
    enabled       BOOL NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE audit_logs (
    id               BIGSERIAL PRIMARY KEY,
    admin_user_id    BIGINT REFERENCES admin_users(id) ON DELETE SET NULL,
    action           TEXT NOT NULL,
    target           TEXT NOT NULL DEFAULT '',
    detail           JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
