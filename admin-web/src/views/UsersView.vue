<template>
  <div>
    <div class="page-title">用户与宠物</div>
    <p class="page-desc">用户列表、宠物档案概览与积分总流水对账（发放 = 正流水和，消耗 = 负流水和）。封禁用户后其 Token 接口被拒绝。</p>

    <el-tabs v-model="tab">
      <el-tab-pane label="用户列表" name="users">
        <el-table :data="users" border>
          <el-table-column prop="id" label="ID" width="80" />
          <el-table-column prop="phone" label="手机号" width="150" />
          <el-table-column prop="nickname" label="昵称" width="140" />
          <el-table-column prop="birthday" label="生日(月-日)" width="120" />
          <el-table-column prop="region" label="地区" width="90" />
          <el-table-column label="积分余额" width="120">
            <template #default="{ row }"><b style="color: #d98a2b">⭐ {{ row.points }}</b></template>
          </el-table-column>
          <el-table-column label="状态" width="100">
            <template #default="{ row }">
              <el-tag v-if="row.status === 'banned'" type="danger">已封禁</el-tag>
              <el-tag v-else type="success">正常</el-tag>
            </template>
          </el-table-column>
          <el-table-column label="操作" width="160">
            <template #default="{ row }">
              <el-button v-if="row.status !== 'banned'" size="small" type="danger" plain @click="setStatus(row, 'banned')">封禁</el-button>
              <el-button v-else size="small" type="success" plain @click="setStatus(row, 'active')">解封</el-button>
            </template>
          </el-table-column>
        </el-table>
      </el-tab-pane>

      <el-tab-pane label="宠物档案" name="pets">
        <el-table :data="pets" border>
          <el-table-column prop="id" label="ID" width="80" />
          <el-table-column prop="name" label="宠物名" width="140" />
          <el-table-column prop="species" label="物种" width="110" />
          <el-table-column prop="persona_code" label="人设编码" width="160" />
          <el-table-column prop="interactions" label="互动次数" width="110" />
          <el-table-column prop="chat_count" label="聊天轮次" width="110" />
          <el-table-column prop="background" label="背景主题" width="130" />
        </el-table>
      </el-tab-pane>

      <el-tab-pane label="积分流水（对账）" name="ledger">
        <div style="margin-bottom: 12px; color: #9a8f77; font-size: 13px">
          发放合计 <b style="color:#d98a2b">{{ issued }}</b> · 消耗合计 <b style="color:#232a4d">{{ consumed }}</b> · 共 {{ ledger.length }} 笔
        </div>
        <el-table :data="ledger.slice().reverse()" border>
          <el-table-column prop="id" label="ID" width="70" />
          <el-table-column prop="user_id" label="用户" width="80" />
          <el-table-column prop="biz_type" label="业务类型" min-width="170" />
          <el-table-column label="变动" width="110">
            <template #default="{ row }">
              <b :style="{ color: row.delta > 0 ? '#d98a2b' : '#c05a7a' }">{{ row.delta > 0 ? '+' : '' }}{{ row.delta }}</b>
            </template>
          </el-table-column>
          <el-table-column prop="balance_after" label="事后余额" width="110" />
          <el-table-column prop="idempotency_key" label="幂等键" min-width="220" show-overflow-tooltip />
        </el-table>
      </el-tab-pane>
    </el-tabs>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { api } from '../api/client'

const tab = ref('users')
const users = ref<any[]>([])
const pets = ref<any[]>([])
const ledger = ref<any[]>([])
const issued = computed(() => ledger.value.filter((l) => l.delta > 0).reduce((s, l) => s + l.delta, 0))
const consumed = computed(() => ledger.value.filter((l) => l.delta < 0).reduce((s, l) => s - l.delta, 0))

async function load() {
  try {
    const [u, l]: any[] = await Promise.all([api.users(), api.ledger()])
    users.value = u.users || []
    pets.value = u.pets || []
    ledger.value = l.ledger || []
  } catch {
    users.value = [{ id: 1, phone: '13800000000', nickname: '演示用户', birthday: '12-25', region: 'CN', points: 1280, status: 'active' }]
    pets.value = [{ id: 1, name: '团团', species: 'cat', persona_code: 'cat_clingy', interactions: 342, chat_count: 96, background: 'bluehour' }]
    ledger.value = [
      { id: 1, user_id: 1, delta: 300, balance_after: 300, biz_type: 'welcome_bonus', idempotency_key: 'welcome:1' },
      { id: 2, user_id: 1, delta: 20, balance_after: 320, biz_type: 'daily_login', idempotency_key: 'daily_login:1:2026-12-23' },
    ]
    ElMessage.warning('后端未连接，当前为演示数据')
  }
}
async function setStatus(row: any, status: string) {
  try {
    await api.setUserStatus(row.id, status)
    ElMessage.success(status === 'banned' ? '已封禁' : '已解封')
  } catch {
    ElMessage.warning('后端未连接，演示模式未生效')
  }
  await load()
}
onMounted(load)
</script>
