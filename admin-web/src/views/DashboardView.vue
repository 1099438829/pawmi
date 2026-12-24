<template>
  <div>
    <div class="page-title">概览 Dashboard</div>
    <p class="page-desc">用户、宠物、对话、积分与节日触发送一览。接口连上 Go 后端（:8080）后为实时数据；未连上时显示演示数据并提示。</p>

    <el-row :gutter="16">
      <el-col v-for="card in cards" :key="card.label" :span="6">
        <el-card shadow="hover" class="stat-card">
          <div class="stat-num">{{ card.value }}</div>
          <div class="stat-label">{{ card.label }}</div>
          <div class="stat-sub">{{ card.sub }}</div>
        </el-card>
      </el-col>
    </el-row>

    <el-card style="margin-top: 18px">
      <template #header><b>运营状态</b></template>
      <el-descriptions :column="2" border>
        <el-descriptions-item label="AI 回复模式">{{ stats.llm_mock ? '内置演示回复（未配置 LLM_API_KEY）' : '真实模型（OpenAI-compatible）' }}</el-descriptions-item>
        <el-descriptions-item label="节日扫描">每小时自动扫描（用户时区）· event_key 幂等防重复扣费</el-descriptions-item>
        <el-descriptions-item label="积分发放总量">{{ stats.points_issued }}</el-descriptions-item>
        <el-descriptions-item label="积分消耗总量">{{ stats.points_consumed }}</el-descriptions-item>
      </el-descriptions>
      <div style="margin-top: 16px; display: flex; gap: 10px; flex-wrap: wrap">
        <el-button type="primary" @click="$router.push('/ai/personas')">去配置人设提示词</el-button>
        <el-button @click="$router.push('/festival')">去配节日模板并手动扫描</el-button>
        <el-button @click="$router.push('/shop/items')">管理商品与限定款</el-button>
      </div>
    </el-card>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive } from 'vue'
import { api } from '../api/client'

const stats: any = reactive({
  users: 0, pets: 0, conversations: 0, messages: 0,
  gifts: 0, points_issued: 0, points_consumed: 0, llm_mock: true,
})

const cards = computed(() => [
  { label: '注册用户', value: stats.users, sub: '累计登录用户' },
  { label: '领养宠物', value: stats.pets, sub: '已完成领养流程' },
  { label: '对话消息', value: stats.messages, sub: `${stats.conversations} 个会话` },
  { label: '节日礼物已触发', value: stats.gifts, sub: '生日/纪念日/节假日' },
])

onMounted(async () => {
  try {
    const d: any = await api.dashboard()
    Object.assign(stats, d)
  } catch {
    Object.assign(stats, { users: 1280, pets: 1042, conversations: 3860, messages: 48210, gifts: 214, points_issued: 186400, points_consumed: 92150, llm_mock: true })
    ElMessage.warning('后端未连接，当前为演示数据（启动 backend-go 后刷新即为真实数据）')
  }
})
</script>

<style scoped>
.stat-card { text-align: center; padding: 6px 0; }
.stat-num { font-size: 32px; font-weight: 800; color: #232a4d; }
.stat-label { font-size: 14px; font-weight: 700; margin-top: 4px; }
.stat-sub { font-size: 12px; color: #9a8f77; margin-top: 3px; }
</style>
