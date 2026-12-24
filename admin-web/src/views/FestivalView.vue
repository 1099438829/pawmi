<template>
  <div>
    <div class="page-title">节日活动配置</div>
    <p class="page-desc">祝福模板决定"送什么特效、说什么话、收多少积分"；节假日日历按 CN/HK 分开维护（代码只查表不算调休，每年运营录入次年）。手动扫描用于上线前验证幂等：同一事件重复点只应扣一次费。</p>

    <div class="toolbar">
      <span>
        <el-button type="warning" :loading="scanning" @click="scan">▶ 手动触发一次节日扫描</el-button>
        <span v-if="scanResult" style="margin-left: 12px; color: #d98a2b; font-weight: 700">{{ scanResult }}</span>
      </span>
      <el-button type="primary" @click="openTemplateCreate">新增祝福模板</el-button>
    </div>

    <el-tabs v-model="tab">
      <el-tab-pane label="祝福模板" name="templates">
        <el-table :data="templates" border>
          <el-table-column prop="event_type" label="事件类型" width="140" />
          <el-table-column prop="holiday_name" label="节日名（节假日类）" width="150" />
          <el-table-column prop="gift_asset_code" label="礼物特效资产" width="180" />
          <el-table-column prop="price_points" label="积分价" width="100" />
          <el-table-column prop="prompt_append" label="提示词追加段（生成祝福语时注入）" min-width="300" show-overflow-tooltip />
          <el-table-column prop="fallback_text" label="兜底文案（LLM 失败时）" min-width="240" show-overflow-tooltip />
          <el-table-column label="操作" width="100">
            <template #default="{ row }"><el-button size="small" @click="openTemplateEdit(row)">编辑</el-button></template>
          </el-table-column>
        </el-table>
      </el-tab-pane>

      <el-tab-pane label="节假日日历" name="calendar">
        <div class="toolbar">
          <el-button @click="importDialog = true">批量导入 JSON</el-button>
          <el-button type="primary" @click="openHolidayCreate">新增日期</el-button>
        </div>
        <el-table :data="holidays" border>
          <el-table-column prop="region" label="地区" width="100" />
          <el-table-column prop="date" label="日期" width="140" />
          <el-table-column prop="name" label="节日" width="180" />
          <el-table-column label="启用" width="90">
            <template #default="{ row }">{{ row.enabled ? '是' : '否' }}</template>
          </el-table-column>
        </el-table>
      </el-tab-pane>
    </el-tabs>

    <!-- 模板弹窗 -->
    <el-dialog v-model="tplDialog" title="祝福模板" width="680px">
      <el-form label-width="120px">
        <el-form-item label="事件类型">
          <el-select v-model="tplForm.event_type" style="width: 240px">
            <el-option label="birthday 生日" value="birthday" />
            <el-option label="anniversary 纪念日" value="anniversary" />
            <el-option label="holiday 节假日" value="holiday" />
          </el-select>
        </el-form-item>
        <el-form-item label="节日名"><el-input v-model="tplForm.holiday_name" placeholder="节假日类填写，如 春节" /></el-form-item>
        <el-form-item label="礼物特效资产"><el-input v-model="tplForm.gift_asset_code" placeholder="cake_strawberry / flowers_daisy / gift_box" /></el-form-item>
        <el-form-item label="积分价"><el-input-number v-model="tplForm.price_points" :min="0" :step="10" /></el-form-item>
        <el-form-item label="提示词追加段"><el-input v-model="tplForm.prompt_append" type="textarea" :rows="5" /></el-form-item>
        <el-form-item label="兜底文案"><el-input v-model="tplForm.fallback_text" type="textarea" :rows="3" /></el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="tplDialog = false">取消</el-button>
        <el-button type="primary" @click="saveTemplate">保存</el-button>
      </template>
    </el-dialog>

    <!-- 日历弹窗 -->
    <el-dialog v-model="holDialog" title="新增节假日日期" width="480px">
      <el-form label-width="90px">
        <el-form-item label="地区">
          <el-select v-model="holForm.region" style="width: 200px">
            <el-option label="CN 大陆" value="CN" />
            <el-option label="HK 香港" value="HK" />
          </el-select>
        </el-form-item>
        <el-form-item label="日期"><el-date-picker v-model="holForm.date" type="date" value-format="YYYY-MM-DD" placeholder="选择日期" style="width: 220px" /></el-form-item>
        <el-form-item label="节日名"><el-input v-model="holForm.name" placeholder="如 春节" /></el-form-item>
        <el-form-item label="启用"><el-switch v-model="holForm.enabled" /></el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="holDialog = false">取消</el-button>
        <el-button type="primary" @click="saveHoliday">保存</el-button>
      </template>
    </el-dialog>

    <!-- 导入 -->
    <el-dialog v-model="importDialog" title="批量导入节假日（JSON 数组）" width="640px">
      <el-input v-model="importText" type="textarea" :rows="10" placeholder='[{"region":"CN","date":"2027-02-17","name":"春节","enabled":true}]' />
      <template #footer>
        <el-button @click="importDialog = false">取消</el-button>
        <el-button type="primary" @click="doImport">导入</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { onMounted, reactive, ref } from 'vue'
import { api } from '../api/client'

const tab = ref('templates')
const templates = ref<any[]>([])
const holidays = ref<any[]>([])
const scanning = ref(false)
const scanResult = ref('')
const tplDialog = ref(false)
const holDialog = ref(false)
const importDialog = ref(false)
const importText = ref('')
const tplForm: any = reactive({ id: 0, event_type: 'birthday', holiday_name: '', gift_asset_code: 'cake_strawberry', price_points: 300, prompt_append: '', fallback_text: '' })
const holForm: any = reactive({ region: 'CN', date: '', name: '', enabled: true })

async function load() {
  try {
    const [t, h]: any[] = await Promise.all([api.templates(), api.holidays()])
    templates.value = t.templates || []
    holidays.value = h.holidays || []
  } catch {
    templates.value = [
      { id: 1, event_type: 'birthday', gift_asset_code: 'cake_strawberry', price_points: 300, prompt_append: '今天是主人 {{owner_name}} 的生日…', fallback_text: '主人！生日快乐呀！蛋糕是我特意给你留的…' },
      { id: 2, event_type: 'anniversary', gift_asset_code: 'gift_box', price_points: 200, prompt_append: '今天是纪念日…', fallback_text: '今天是我们的日子呢！小礼物送给你…' },
      { id: 3, event_type: 'holiday', gift_asset_code: 'flowers_daisy', price_points: 150, prompt_append: '今天是 {{holiday_name}}…', fallback_text: '节日快乐呀！我一直陪着你…' },
    ]
    holidays.value = [
      { region: 'HK', date: '2026-12-25', name: '圣诞节', enabled: true },
      { region: 'CN', date: '2027-01-01', name: '元旦', enabled: true },
      { region: 'CN', date: '2027-02-17', name: '春节', enabled: true },
    ]
    ElMessage.warning('后端未连接，当前为演示数据')
  }
}
function openTemplateCreate() {
  Object.assign(tplForm, { id: 0, event_type: 'birthday', holiday_name: '', gift_asset_code: 'cake_strawberry', price_points: 300, prompt_append: '', fallback_text: '' })
  tplDialog.value = true
}
function openTemplateEdit(row: any) { Object.assign(tplForm, { ...row }); tplDialog.value = true }
async function saveTemplate() {
  try { await api.saveTemplate({ ...tplForm }); ElMessage.success('模板已保存') } catch { ElMessage.warning('后端未连接，演示模式未保存') }
  tplDialog.value = false
  await load()
}
function openHolidayCreate() { Object.assign(holForm, { region: 'CN', date: '', name: '', enabled: true }); holDialog.value = true }
async function saveHoliday() {
  try { await api.saveHoliday({ ...holForm }); ElMessage.success('已添加') } catch { ElMessage.warning('后端未连接，演示模式未保存') }
  holDialog.value = false
  await load()
}
async function doImport() {
  try {
    const arr = JSON.parse(importText.value)
    const d: any = await api.importHolidays({ holidays: arr })
    ElMessage.success(`导入完成：${d.imported || arr.length} 条`)
  } catch { ElMessage.warning('导入失败，请检查 JSON（或后端未连接）') }
  importDialog.value = false
  await load()
}
async function scan() {
  scanning.value = true
  try {
    const d: any = await api.festivalScan()
    scanResult.value = `本次新建礼物 ${d.created} 份（再次点击应为 0，验证幂等）`
    ElMessage.success('扫描完成')
  } catch {
    scanResult.value = '后端未连接，无法执行扫描（启动 backend-go 后重试）'
  } finally {
    scanning.value = false
  }
}
onMounted(load)
</script>
