-- 0002 商店索引补充（种子数据的落库由 pgstore.ensureSeed 幂等补种负责，与 migrations 分工：
-- migrations 只管结构，seed.go 是人设/商品的唯一数据源头，避免双写导致 id 漂移）
CREATE INDEX IF NOT EXISTS shop_items_enabled_slot_idx ON shop_items(enabled, slot, price_points);
