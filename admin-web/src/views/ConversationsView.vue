<template>
  <div>
    <div class="page-title">对话抽检</div>
    <p class="page-desc">按会话查看完整对话，用于质量与成本排查（正式版再按用户/关键词服务端检索）。被安全过滤标记的消息在「安全与审核」页集中处理。</p>

    <div class="toolbar">
      <el-input v-model="keyword" placeholder="按内容关键词筛选" style="width: 280px" clearable />
      <span style="color: #9a8f77; font-size: 13px">共 {{ filtered.length }} 个会话</span>
    </div>

    <el-table :data="filtered" border>
      <el-table-column type="expand">
        <template #default="{ row }">
          <div class="msgs">
            <div v-for="m in row.messages" :key="m.id" :class="['msg', m.role === 'user' ? 'me' : 'pet']">
              <b>{{ m.role === 'user' ? '用户' : '🐾 宠物' }}：</b>{{ m.content }}
              <el-tag v-if="m.flagged" size="small" type="danger" style="margin-left: 8px">已标记{{ m.crisis ? ' · CRISIS' : '' }}</el-tag>
            </div>
            <el-empty v-if="!row.messages?.length" description="暂无消息" />
          </div>
        </template>
      </el-table-column>
      <el-table-column prop="id" label="会话ID" width="100" />
      <el-table-column prop="user_id" label="用户ID" width="100" />
      <el-table-column prop="pet_id" label="宠物ID" width="100" />
      <el-table-column label="轮次" width="90">
        <template #default="{ row }">{{ Math.floor((row.messages || []).length / 2) }}</template>
      </el-table-column>
      <el-table-column label="最近一句" min-width="320" show-overflow-tooltip>
        <template #default="{ row }">{{ lastText(row) }}</template>
      </el-table-column>
    </el-table>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { api } from '../api/client'

const list = ref<any[]>([])
const keyword = ref('')

const filtered = computed(() => {
  if (!keyword.value) return list.value
  return list.value.filter((c) => (c.messages || []).some((m: any) => String(m.content).includes(keyword.value)))
})

function lastText(row: any) {
  const msgs = row.messages || []
  return msgs.length ? msgs[msgs.length - 1].content : ''
}

async function load() {
  try {
    const d: any = await api.conversations()
    list.value = d.conversations || []
  } catch {
    list.value = [
      {
        id: 1, user_id: 1, pet_id: 1,
        messages: [
          { id: 1, role: 'user', content: '今天好累', flagged: false },
          { id: 2, role: 'assistant', content: '辛苦了……让我蹭蹭你好不好？今天先不想那么多，我陪着你。', flagged: false },
        ],
      },
    ]
    ElMessage.warning('后端未连接，当前为演示数据（用 Flutter 聊一句后这里会出现真实会话）')
  }
}
onMounted(load)
</script>

<style scoped>
.msgs { padding: 10px 18px; }
.msg { margin: 7px 0; font-size: 13.5px; line-height: 1.7; padding: 9px 13px; border-radius: 14px; max-width: 84%; }
.msg.me { background: #232a4d; color: #fff; margin-left: auto; }
.msg.pet { background: #fffdf8; border: 1.5px solid #ede0c8; }
</style>
