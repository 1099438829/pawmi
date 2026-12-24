<template>
  <div>
    <div class="page-title">宠物人设提示词库</div>
    <p class="page-desc">每种宠物绑定一套默认人设，也可新建性格随时切换并上架到领养页。修改后即刻对新对话生效；变量 &#123;&#123;pet_name&#125;&#125; / &#123;&#123;owner_name&#125;&#125; 由后端组装时替换。</p>

    <div class="toolbar">
      <el-input v-model="keyword" placeholder="搜索名称 / 编码 / 物种" style="width: 260px" clearable />
      <div style="display: flex; gap: 10px">
        <el-button @click="importDialog = true">批量导入 JSON</el-button>
        <el-button type="primary" @click="openCreate">新建人设</el-button>
      </div>
    </div>

    <el-table :data="filtered" border>
      <el-table-column prop="persona_code" label="编码 code" width="150" />
      <el-table-column prop="name" label="人设名" width="140" />
      <el-table-column label="物种" width="100">
        <template #default="{ row }">{{ speciesLabel(row.species) }}</template>
      </el-table-column>
      <el-table-column prop="tagline" label="App 内一句话自述" min-width="180" show-overflow-tooltip />
      <el-table-column prop="temperature" label="温度" width="80" />
      <el-table-column prop="max_output_tokens" label="Token上限" width="100" />
      <el-table-column label="默认款" width="90">
        <template #default="{ row }"><el-tag v-if="row.is_default" type="success">默认</el-tag><span v-else>—</span></template>
      </el-table-column>
      <el-table-column label="状态" width="90">
        <template #default="{ row }">
          <el-tag v-if="row.enabled" type="success">启用</el-tag><el-tag v-else type="info">已禁用</el-tag>
        </template>
      </el-table-column>
      <el-table-column label="操作" width="250" fixed="right">
        <template #default="{ row }">
          <el-button size="small" @click="openEdit(row)">编辑</el-button>
          <el-button size="small" @click="openTest(row)">试聊</el-button>
          <el-button size="small" type="danger" plain @click="disable(row)">禁用</el-button>
        </template>
      </el-table-column>
    </el-table>

    <!-- 编辑/新建 -->
    <el-dialog v-model="dialog" :title="form.id ? '编辑人设' : '新建人设'" width="760px">
      <el-form label-width="110px">
        <el-form-item label="编码 code"><el-input v-model="form.persona_code" placeholder="如 cat_sweet2（全局唯一）" /></el-form-item>
        <el-form-item label="人设名"><el-input v-model="form.name" placeholder="如 粘人小猫咪" /></el-form-item>
        <el-form-item label="绑定物种">
          <el-select v-model="form.species" style="width: 220px">
            <el-option label="小猫 cat" value="cat" />
            <el-option label="小狗 dog" value="dog" />
            <el-option label="小兔子 rabbit" value="rabbit" />
            <el-option label="仓鼠 hamster" value="hamster" />
          </el-select>
        </el-form-item>
        <el-form-item label="一句话自述"><el-input v-model="form.tagline" placeholder="领养页性格卡上展示" /></el-form-item>
        <el-form-item label="示例首句"><el-input v-model="form.example" placeholder="如「主人回来啦……」" /></el-form-item>
        <el-form-item label="系统提示词正文">
          <el-input v-model="form.prompt_text" type="textarea" :rows="9" placeholder="粘贴 docs/02 中的人设模板正文，变量 {{pet_name}} / {{owner_name}} 保持原样" />
        </el-form-item>
        <el-form-item label="LLM 失败保底句"><el-input v-model="form.fallback_greeting" placeholder="模型超时时宠物说的第一句" /></el-form-item>
        <el-row :gutter="16">
          <el-col :span="8"><el-form-item label="温度"><el-input-number v-model="form.temperature" :step="0.05" :min="0" :max="1.2" /></el-form-item></el-col>
          <el-col :span="8"><el-form-item label="Token上限"><el-input-number v-model="form.max_output_tokens" :min="50" :step="10" /></el-form-item></el-col>
          <el-col :span="8">
            <el-form-item label="物种默认款"><el-switch v-model="form.is_default" /></el-form-item>
          </el-col>
        </el-row>
        <el-form-item label="启用"><el-switch v-model="form.enabled" /></el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dialog = false">取消</el-button>
        <el-button type="primary" @click="save">保存并生效</el-button>
      </template>
    </el-dialog>

    <!-- 试聊 -->
    <el-dialog v-model="testDialog" title="人设试聊预览" width="620px">
      <p style="font-size: 13px; color: #9a8f77; margin-bottom: 12px">以「${testPersona?.name}」的口吻回复（走后端 test-chat，真实模型或演示回复）</p>
      <el-input v-model="testMessage" placeholder="输入一句话，如：今天好累" @keyup.enter="doTest" />
      <el-button type="primary" style="margin-top: 12px" :loading="testing" @click="doTest">发送试聊</el-button>
      <div v-if="testReply" class="test-reply">🐾 {{ testReply }}</div>
    </el-dialog>

    <!-- 批量导入 -->
    <el-dialog v-model="importDialog" title="批量导入人设（JSON 数组）" width="700px">
      <p style="font-size: 13px; color: #9a8f77; margin-bottom: 10px">粘贴 JSON 数组，字段与列表一致（persona_code/name/species/tagline/prompt_text/temperature/max_output_tokens/is_default/enabled）；CSV 导入见后端接口 POST /admin/personas/import。</p>
      <el-input v-model="importText" type="textarea" :rows="12" placeholder='[{"persona_code":"cat_new","name":"新性格猫","species":"cat","tagline":"……","prompt_text":"你是……","temperature":0.8,"max_output_tokens":220,"is_default":false,"enabled":true}]' />
      <template #footer>
        <el-button @click="importDialog = false">取消</el-button>
        <el-button type="primary" @click="doImport">导入</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { api } from '../api/client'

const list = ref<any[]>([])
const keyword = ref('')
const dialog = ref(false)
const importDialog = ref(false)
const importText = ref('')
const testDialog = ref(false)
const testPersona = ref<any>(null)
const testMessage = ref('今天好累')
const testReply = ref('')
const testing = ref(false)
const form: any = reactive({
  id: 0, persona_code: '', name: '', species: 'cat', tagline: '', example: '',
  prompt_text: '', fallback_greeting: '', temperature: 0.85, max_output_tokens: 220,
  is_default: false, enabled: true,
})

const speciesLabel = (s: string) => ({ cat: '小猫', dog: '小狗', rabbit: '小兔子', hamster: '仓鼠' } as any)[s] || s
const filtered = computed(() =>
  list.value.filter((p) => !keyword.value || `${p.persona_code} ${p.name} ${p.species}`.includes(keyword.value)),
)

const demoRows = [
  { id: 1, persona_code: 'cat_clingy', name: '粘人小猫咪', species: 'cat', tagline: '最喜欢蹭蹭你、求摸摸的小猫咪', prompt_text: '你是粘人小猫咪…（演示数据）', fallback_greeting: '主人回来啦！让我蹭蹭……', temperature: 0.85, max_output_tokens: 220, is_default: true, enabled: true },
  { id: 2, persona_code: 'cat_cool', name: '高冷短毛猫', species: 'cat', tagline: '话不多，但一直都在', prompt_text: '你是高冷短毛猫…（演示数据）', fallback_greeting: '……你回来了。', temperature: 0.55, max_output_tokens: 160, is_default: false, enabled: true },
  { id: 3, persona_code: 'dog_lively', name: '活泼小狗', species: 'dog', tagline: '元气满满，随时为你摇尾巴', prompt_text: '你是活泼小狗…（演示数据）', fallback_greeting: '主人主人！你来啦！', temperature: 0.9, max_output_tokens: 240, is_default: true, enabled: true },
  { id: 4, persona_code: 'rabbit_calm', name: '安静小兔子', species: 'rabbit', tagline: '温柔耐心，最会好好听你说话', prompt_text: '你是安静小兔子…（演示数据）', fallback_greeting: '你好呀……我慢慢听。', temperature: 0.65, max_output_tokens: 200, is_default: true, enabled: true },
  { id: 5, persona_code: 'hamster_foodie', name: '贪吃仓鼠', species: 'hamster', tagline: '慢半拍，满脑子都是好吃的', prompt_text: '你是贪吃仓鼠…（演示数据）', fallback_greeting: '唔……你来啦。', temperature: 0.8, max_output_tokens: 200, is_default: true, enabled: true },
]

async function load() {
  try {
    const d: any = await api.personas()
    list.value = d.personas || []
  } catch {
    list.value = demoRows
    ElMessage.warning('后端未连接，当前为演示数据（完整提示词见 docs/02）')
  }
}
function openCreate() {
  Object.assign(form, { id: 0, persona_code: '', name: '', species: 'cat', tagline: '', example: '', prompt_text: '', fallback_greeting: '', temperature: 0.85, max_output_tokens: 220, is_default: false, enabled: true })
  dialog.value = true
}
function openEdit(row: any) {
  Object.assign(form, { ...row })
  dialog.value = true
}
async function save() {
  if (!form.persona_code || !form.name) { ElMessage.warning('编码与人设名必填'); return }
  try {
    await api.savePersona({ ...form })
    ElMessage.success('人设已保存并生效')
  } catch {
    ElMessage.warning('后端未连接，演示模式未保存')
  }
  dialog.value = false
  await load()
}
async function disable(row: any) {
  await ElMessageBox.confirm(`确定禁用「${row.name}」？领养页将不再展示，正在用该人设的宠物会回落物种默认款。`, '禁用确认')
  try {
    await api.disablePersona(row.persona_code)
    ElMessage.success('已禁用')
  } catch {
    ElMessage.warning('后端未连接，演示模式未生效')
  }
  await load()
}
function openTest(row: any) {
  testPersona.value = row
  testReply.value = ''
  testDialog.value = true
}
async function doTest() {
  if (!testPersona.value) return
  testing.value = true
  try {
    const d: any = await api.testChat(testPersona.value.persona_code, testMessage.value)
    testReply.value = d.reply
  } catch {
    testReply.value = '（后端未连接）演示回复：嗯嗯，我在听呢，辛苦了……让我陪陪你。'
  } finally {
    testing.value = false
  }
}
async function doImport() {
  try {
    const d: any = await api.importPersonasRaw(importText.value)
    ElMessage.success(`导入完成：${d.imported || 0} 条`)
  } catch {
    ElMessage.warning('导入失败，请检查 JSON 格式（或后端未连接）')
  }
  importDialog.value = false
  await load()
}
onMounted(load)
</script>

<style scoped>
.test-reply {
  margin-top: 16px;
  background: #fffdf8;
  border: 1.5px solid #ede0c8;
  border-radius: 18px;
  padding: 14px 16px;
  font-size: 14px;
  line-height: 1.7;
}
</style>
