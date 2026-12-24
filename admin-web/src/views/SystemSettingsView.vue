<template>
  <div>
    <div class="page-title">系统设置</div>
    <p class="page-desc">免责声明、各地区危机热线、推送模板。危机话术会按用户 region 自动选取对应热线；上线前请运营逐一核实热线号码（影响合规审核）。</p>

    <el-card style="max-width: 860px">
      <el-form label-width="150px" v-loading="loading">
        <el-form-item label="免责声明文案">
          <el-input v-model="form.disclaimer" type="textarea" :rows="2" />
        </el-form-item>
        <el-form-item label="危机热线 · 香港 HK">
          <el-input v-model="form.crisis_hotline_hk" placeholder="如 撒玛利亚会 2389 2222 · 生命热线 2382 0000（香港）" />
        </el-form-item>
        <el-form-item label="危机热线 · 大陆 CN">
          <el-input v-model="form.crisis_hotline_cn" placeholder="上线前运营核实后填写" />
        </el-form-item>
        <el-form-item label="危机热线 · 其他地区">
          <el-input v-model="form.crisis_hotline_other" placeholder="如 988 Suicide and Crisis Lifeline（美国）" />
        </el-form-item>
        <el-form-item label="生日推送模板">
          <el-input v-model="form.push_birthday_template" placeholder="{{pet_name}} 给你准备了一个小惊喜 🎂" />
        </el-form-item>
        <el-form-item>
          <el-button type="primary" @click="save">保存设置</el-button>
          <span style="margin-left: 12px; font-size: 12px; color: #9a8f77">变量：&#123;&#123;pet_name&#125;&#125; &#123;&#123;owner_name&#125;&#125;</span>
        </el-form-item>
      </el-form>
    </el-card>

    <el-card style="max-width: 860px; margin-top: 18px">
      <template #header><b>上线前检查清单</b></template>
      <ul class="checklist">
        <li>HTTPS 证书与生产域名、JWT_SECRET、管理员账号密码已替换默认值</li>
        <li>LLM_API_KEY 已配置且模型连通性测试通过（或明确使用演示回复不可上线）</li>
        <li>CN/HK 次年节假日日历已导入（「节日活动」页可查）</li>
        <li>隐私政策写明：聊天与记忆数据的存储位置、导出/删除路径、未成年人提示</li>
        <li>夜间安静模式与推送权限文案过审（App Store / 应用宝类渠道）</li>
      </ul>
    </el-card>
  </div>
</template>

<script setup lang="ts">
import { onMounted, reactive, ref } from 'vue'
import { api } from '../api/client'

const loading = ref(false)
const form: any = reactive({
  disclaimer: 'Pawmi 是 AI 宠物，不能提供医疗建议。如遇危机，请寻求专业帮助。',
  crisis_hotline_hk: '撒玛利亚会 2389 2222 · 生命热线 2382 0000（香港）',
  crisis_hotline_cn: '',
  crisis_hotline_other: '',
  push_birthday_template: '{{pet_name}} 给你准备了一个小惊喜 🎂',
})

async function load() {
  loading.value = true
  try {
    const d: any = await api.settings()
    Object.assign(form, d)
  } catch {
    ElMessage.warning('后端未连接，当前为演示数据')
  } finally {
    loading.value = false
  }
}
async function save() {
  try {
    await api.saveSettings({ ...form })
    ElMessage.success('系统设置已保存')
  } catch {
    ElMessage.warning('后端未连接，演示模式未保存')
  }
}
onMounted(load)
</script>

<style scoped>
.checklist { font-size: 13.5px; color: #5b5342; line-height: 2; padding-left: 20px; }
</style>
