<template>
  <div>
    <div class="page-title">积分规则</div>
    <p class="page-desc">每日登录 / 聊天 / 互动 / 任务的数值与日上限（docs/04）。改动即时生效于新发放；节日惊喜包价格在「我的惊喜开关 / 节日模板」中快照，改价不影响已开启用户的当期价格。</p>

    <el-table :data="rules" border>
      <el-table-column prop="rule_code" label="规则编码" width="200" />
      <el-table-column prop="name" label="规则名" min-width="160" />
      <el-table-column label="每次积分" width="180">
        <template #default="{ row }"><el-input-number v-model="row.points" :min="0" /></template>
      </el-table-column>
      <el-table-column label="每日上限(积分)" width="200">
        <template #default="{ row }"><el-input-number v-model="row.daily_limit" :min="0" /></template>
      </el-table-column>
      <el-table-column label="启用" width="100">
        <template #default="{ row }">{{ row.enabled ? '是' : '否' }}</template>
      </el-table-column>
      <el-table-column label="操作" width="120">
        <template #default="{ row }">
          <el-button size="small" type="primary" @click="save(row)">保存</el-button>
        </template>
      </el-table-column>
    </el-table>

    <el-card style="margin-top: 18px">
      <template #header><b>节日惊喜包价格（参考）</b></template>
      <el-descriptions :column="3" border>
        <el-descriptions-item label="生日惊喜包">300 积分 / 次</el-descriptions-item>
        <el-descriptions-item label="纪念日惊喜包">200 积分 / 次</el-descriptions-item>
        <el-descriptions-item label="节假日惊喜包">150 积分 / 次</el-descriptions-item>
      </el-descriptions>
      <p style="font-size: 12.5px; color: #9a8f77; margin-top: 12px; line-height: 1.7">
        模板侧价格在「节日活动」页维护；用户侧快照价在开启开关时写入 festival_subscriptions，余额不足时提前 3 天提醒、到期降级普通祝福且不扣费。
      </p>
    </el-card>
  </div>
</template>

<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { api } from '../api/client'

const rules = ref<any[]>([])

async function load() {
  try {
    const d: any = await api.rules()
    rules.value = d.rules || []
  } catch {
    rules.value = [
      { rule_code: 'welcome_bonus', name: '注册赠送', points: 300, daily_limit: 0, enabled: true },
      { rule_code: 'daily_login', name: '每日登录', points: 20, daily_limit: 20, enabled: true },
      { rule_code: 'chat_message', name: '有效聊天', points: 2, daily_limit: 40, enabled: true },
      { rule_code: 'pet_interact', name: '点宠物互动', points: 1, daily_limit: 10, enabled: true },
      { rule_code: 'daily_mood', name: '写今日心情', points: 10, daily_limit: 10, enabled: true },
      { rule_code: 'anniversary_created', name: '录入纪念日', points: 15, daily_limit: 75, enabled: true },
      { rule_code: 'outfit_change', name: '完成换装', points: 10, daily_limit: 10, enabled: true },
    ]
    ElMessage.warning('后端未连接，当前为演示数据')
  }
}
async function save(row: any) {
  try {
    await api.saveRule(row.rule_code, { points: row.points, daily_limit: row.daily_limit })
    ElMessage.success(`规则 ${row.rule_code} 已保存`)
  } catch {
    ElMessage.warning('后端未连接，演示模式未保存')
  }
}
onMounted(load)
</script>
