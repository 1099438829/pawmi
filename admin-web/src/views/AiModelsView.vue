<template>
  <div>
    <div class="page-title">AI 模型配置</div>
    <p class="page-desc">切换供应商与模型、调整温度/上下文长度等参数。这里保存的是配置组；人设页另存每种宠物的建议温度（见人设库）。未配置 LLM_API_KEY 时后端自动使用演示回复。</p>

    <el-tabs v-model="tab">
      <el-tab-pane label="模型列表" name="models">
        <div class="toolbar">
          <span style="color: #9a8f77; font-size: 13px">API Key 在后端环境变量 LLM_API_KEY 配置，此处只登记元信息与掩码</span>
          <el-button type="primary" @click="openModelDialog">新增模型</el-button>
        </div>
        <el-table :data="models" border>
          <el-table-column prop="provider" label="供应商" width="170" />
          <el-table-column prop="model_name" label="模型" min-width="200" />
          <el-table-column prop="base_url" label="Base URL" min-width="240" show-overflow-tooltip />
          <el-table-column prop="api_key_masked" label="Key（掩码）" width="190" />
          <el-table-column label="状态" width="120">
            <template #default="{ row }">
              <el-tag v-if="row.is_default" type="success">默认</el-tag>
              <el-tag v-else-if="row.enabled">启用</el-tag>
              <el-tag v-else type="info">停用</el-tag>
            </template>
          </el-table-column>
        </el-table>
      </el-tab-pane>

      <el-tab-pane label="参数配置组" name="configs">
        <div class="toolbar">
          <span style="color: #9a8f77; font-size: 13px">温度 0–1.2；上下文轮数决定注入历史长度；每日上限防刷成本</span>
          <el-button type="primary" @click="openConfigDialog">新增配置组</el-button>
        </div>
        <el-table :data="configs" border>
          <el-table-column prop="name" label="配置组" min-width="160" />
          <el-table-column prop="temperature" label="温度" width="90" />
          <el-table-column prop="top_p" label="Top P" width="90" />
          <el-table-column prop="max_output_tokens" label="最大输出Token" width="130" />
          <el-table-column prop="context_turns" label="上下文轮数" width="120" />
          <el-table-column prop="daily_chat_limit" label="每日聊天上限" width="130" />
          <el-table-column label="流式" width="80">
            <template #default="{ row }">{{ row.stream_enabled ? '开' : '关' }}</template>
          </el-table-column>
          <el-table-column label="状态" width="120">
            <template #default="{ row }">
              <el-tag v-if="row.is_default" type="success">默认</el-tag>
              <el-tag v-else-if="row.enabled">启用</el-tag>
              <el-tag v-else type="info">停用</el-tag>
            </template>
          </el-table-column>
        </el-table>
      </el-tab-pane>
    </el-tabs>

    <!-- 模型弹窗 -->
    <el-dialog v-model="modelDialog" title="新增模型" width="560px">
      <el-form label-width="100px">
        <el-form-item label="供应商"><el-input v-model="modelForm.provider" placeholder="如 openai-compatible / gemini / deepseek" /></el-form-item>
        <el-form-item label="模型名"><el-input v-model="modelForm.model_name" placeholder="如 gemini-2.5-flash" /></el-form-item>
        <el-form-item label="Base URL"><el-input v-model="modelForm.base_url" placeholder="https://.../v1" /></el-form-item>
        <el-form-item label="API Key"><el-input v-model="modelForm.api_key_masked" type="password" placeholder="保存后仅显示掩码，实际调用读后端环境变量" show-password /></el-form-item>
        <el-form-item label="启用"><el-switch v-model="modelForm.enabled" /></el-form-item>
        <el-form-item label="设为默认"><el-switch v-model="modelForm.is_default" /></el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="modelDialog = false">取消</el-button>
        <el-button type="primary" @click="saveModel">保存</el-button>
      </template>
    </el-dialog>

    <!-- 配置弹窗 -->
    <el-dialog v-model="configDialog" title="新增配置组" width="560px">
      <el-form label-width="120px">
        <el-form-item label="配置组名称"><el-input v-model="configForm.name" placeholder="如 默认陪伴配置" /></el-form-item>
        <el-form-item label="温度 temperature"><el-input-number v-model="configForm.temperature" :step="0.05" :min="0" :max="1.2" /></el-form-item>
        <el-form-item label="Top P"><el-input-number v-model="configForm.top_p" :step="0.05" :min="0" :max="1" /></el-form-item>
        <el-form-item label="最大输出 Token"><el-input-number v-model="configForm.max_output_tokens" :min="50" :step="10" /></el-form-item>
        <el-form-item label="上下文轮数"><el-input-number v-model="configForm.context_turns" :min="1" /></el-form-item>
        <el-form-item label="每日聊天上限"><el-input-number v-model="configForm.daily_chat_limit" :min="10" :step="10" /></el-form-item>
        <el-form-item label="流式输出"><el-switch v-model="configForm.stream_enabled" /></el-form-item>
        <el-form-item label="设为默认"><el-switch v-model="configForm.is_default" /></el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="configDialog = false">取消</el-button>
        <el-button type="primary" @click="saveConfig">保存</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { onMounted, reactive, ref } from 'vue'
import { api } from '../api/client'

const tab = ref('models')
const models = ref<any[]>([])
const configs = ref<any[]>([])
const modelDialog = ref(false)
const configDialog = ref(false)
const modelForm: any = reactive({ provider: 'openai-compatible', model_name: '', base_url: '', api_key_masked: '', enabled: true, is_default: false })
const configForm: any = reactive({ name: '', temperature: 0.8, top_p: 0.9, max_output_tokens: 220, context_turns: 20, daily_chat_limit: 200, stream_enabled: true, is_default: false, enabled: true })

async function load() {
  try {
    const [m, c]: any[] = await Promise.all([api.models(), api.configs()])
    models.value = m.models || []
    configs.value = c.configs || []
  } catch {
    models.value = [
      { provider: 'mock', model_name: 'pawmi-mock-replies', base_url: '', api_key_masked: '内置演示', enabled: true, is_default: true },
      { provider: 'openai-compatible', model_name: 'gemini-2.5-flash', base_url: 'https://generativelanguage.googleapis.com/v1beta/openai/', api_key_masked: '未配置', enabled: false, is_default: false },
    ]
    configs.value = [{ name: '默认陪伴配置', temperature: 0.8, top_p: 0.9, max_output_tokens: 220, context_turns: 20, daily_chat_limit: 200, stream_enabled: true, enabled: true, is_default: true }]
    ElMessage.warning('后端未连接，当前为演示数据')
  }
}
function openModelDialog() { Object.assign(modelForm, { provider: 'openai-compatible', model_name: '', base_url: '', api_key_masked: '', enabled: true, is_default: false }); modelDialog.value = true }
function openConfigDialog() { Object.assign(configForm, { name: '', temperature: 0.8, top_p: 0.9, max_output_tokens: 220, context_turns: 20, daily_chat_limit: 200, stream_enabled: true, is_default: false }); configDialog.value = true }
async function saveModel() {
  try { await api.saveModel({ ...modelForm }); ElMessage.success('模型已保存'); modelDialog.value = false; await load() }
  catch { ElMessage.warning('后端未连接，演示模式未保存'); modelDialog.value = false }
}
async function saveConfig() {
  try { await api.saveConfig({ ...configForm }); ElMessage.success('配置组已保存'); configDialog.value = false; await load() }
  catch { ElMessage.warning('后端未连接，演示模式未保存'); configDialog.value = false }
}
onMounted(load)
</script>
