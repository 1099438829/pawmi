<template>
  <div>
    <div class="page-title">安全词与敏感对话审核</div>
    <p class="page-desc">安全词分级：block 拦截并走危机话术、warn 标记待审、replace 替换。危机热线文本在「系统设置」按地区维护；所有被标记对话在此抽检（通过/隐藏在正式版接工单流，此处先提供查看与留痕入口）。</p>

    <el-row :gutter="16">
      <el-col :span="12">
        <el-card>
          <template #header>
            <div style="display:flex;justify-content:space-between;align-items:center">
              <b>安全词库</b>
              <el-button type="primary" size="small" @click="dialog = true">新增安全词</el-button>
            </div>
          </template>
          <el-table :data="words" border>
            <el-table-column prop="word" label="词" width="140" />
            <el-table-column label="级别" width="110">
              <template #default="{ row }">
                <el-tag v-if="row.level === 'block'" type="danger">block 拦截</el-tag>
                <el-tag v-else-if="row.level === 'warn'" type="warning">warn 标记</el-tag>
                <el-tag v-else>replace 替换</el-tag>
              </template>
            </el-table-column>
            <el-table-column prop="replacement" label="替换为" width="120" />
            <el-table-column label="启用" width="80">
              <template #default="{ row }">{{ row.enabled ? '是' : '否' }}</template>
            </el-table-column>
            <el-table-column label="操作" width="100">
              <template #default="{ row }">
                <el-button size="small" type="danger" plain @click="remove(row)">删除</el-button>
              </template>
            </el-table-column>
          </el-table>
        </el-card>
      </el-col>
      <el-col :span="12">
        <el-card>
          <template #header><b>敏感对话（待审核 {{ flagged.length }}）</b></template>
          <el-table :data="flagged" border>
            <el-table-column prop="role" label="角色" width="90" />
            <el-table-column prop="content" label="内容" min-width="220" show-overflow-tooltip />
            <el-table-column label="危机" width="80">
              <template #default="{ row }"><el-tag v-if="row.crisis" type="danger">CRISIS</el-tag><span v-else>—</span></template>
            </el-table-column>
          </el-table>
          <el-empty v-if="!flagged.length" description="暂无被标记的对话（用户聊到敏感/危机词时会出现在这里）" />
        </el-card>
      </el-col>
    </el-row>

    <el-dialog v-model="dialog" title="新增安全词" width="460px">
      <el-form label-width="90px">
        <el-form-item label="词"><el-input v-model="form.word" /></el-form-item>
        <el-form-item label="级别">
          <el-select v-model="form.level" style="width: 220px">
            <el-option label="block 拦截（危机话术）" value="block" />
            <el-option label="warn 标记待审" value="warn" />
            <el-option label="replace 替换" value="replace" />
          </el-select>
        </el-form-item>
        <el-form-item label="替换为"><el-input v-model="form.replacement" placeholder="level=replace 时生效" /></el-form-item>
        <el-form-item label="启用"><el-switch v-model="form.enabled" /></el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dialog = false">取消</el-button>
        <el-button type="primary" @click="save">保存</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { onMounted, reactive, ref } from 'vue'
import { api } from '../api/client'

const words = ref<any[]>([])
const flagged = ref<any[]>([])
const dialog = ref(false)
const form: any = reactive({ word: '', level: 'warn', replacement: '', enabled: true })

async function load() {
  try {
    const [w, f]: any[] = await Promise.all([api.safetyWords(), api.flaggedMessages()])
    words.value = w.words || []
    flagged.value = f.messages || []
  } catch {
    words.value = [
      { id: 1, word: '想死', level: 'block', replacement: '', enabled: true },
      { id: 2, word: '轻生', level: 'block', replacement: '', enabled: true },
      { id: 3, word: '赌博', level: 'warn', replacement: '', enabled: true },
    ]
    ElMessage.warning('后端未连接，当前为演示数据')
  }
}
async function save() {
  try { await api.saveSafetyWord({ ...form }); ElMessage.success('已保存') }
  catch { ElMessage.warning('后端未连接，演示模式未保存') }
  dialog.value = false
  await load()
}
async function remove(row: any) {
  try { await api.deleteSafetyWord(row.id); ElMessage.success('已删除') } catch { ElMessage.warning('后端未连接，演示模式未生效') }
  await load()
}
onMounted(load)
</script>
