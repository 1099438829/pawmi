<template>
  <div>
    <div class="page-title">商品管理</div>
    <p class="page-desc">商店装扮：服装/头饰/项圈/背景/道具，统一骨骼槽位跨物种复用；节日限定设置定时上架窗口（on_sale_at / off_sale_at），窗口外 App 不展示、购买接口拒绝。</p>

    <div class="toolbar">
      <el-select v-model="catFilter" placeholder="分类筛选" clearable style="width: 180px">
        <el-option label="全部" value="" />
        <el-option label="服装 outfit" value="outfit" />
        <el-option label="头饰 headwear" value="headwear" />
        <el-option label="项圈 collar" value="collar" />
        <el-option label="背景 background" value="background" />
        <el-option label="道具 prop" value="prop" />
        <el-option label="节日限定 limited" value="limited" />
      </el-select>
      <el-button type="primary" @click="openCreate">新增商品</el-button>
    </div>

    <el-table :data="filtered" border>
      <el-table-column label="图" width="70">
        <template #default="{ row }"><span style="font-size: 26px">{{ row.emoji || '🎁' }}</span></template>
      </el-table-column>
      <el-table-column prop="name" label="商品名" min-width="160" />
      <el-table-column prop="item_code" label="编码" width="150" />
      <el-table-column prop="category" label="分类" width="120" />
      <el-table-column prop="slot" label="槽位" width="110" />
      <el-table-column label="积分价" width="100">
        <template #default="{ row }"><b style="color: #d98a2b">⭐ {{ row.price_points }}</b></template>
      </el-table-column>
      <el-table-column label="限定窗口" min-width="260" show-overflow-tooltip>
        <template #default="{ row }">
          <span v-if="row.is_limited">{{ row.on_sale_at || '立即' }} → {{ row.off_sale_at || '长期' }}</span>
          <span v-else>—</span>
        </template>
      </el-table-column>
      <el-table-column label="状态" width="90">
        <template #default="{ row }">
          <el-tag v-if="row.enabled" type="success">在售</el-tag><el-tag v-else type="info">已下架</el-tag>
        </template>
      </el-table-column>
      <el-table-column label="操作" width="180" fixed="right">
        <template #default="{ row }">
          <el-button size="small" @click="openEdit(row)">编辑</el-button>
          <el-button size="small" type="danger" plain @click="offShelf(row)">下架</el-button>
        </template>
      </el-table-column>
    </el-table>

    <el-dialog v-model="dialog" :title="form.id ? '编辑商品' : '新增商品'" width="640px">
      <el-form label-width="110px">
        <el-form-item label="商品名"><el-input v-model="form.name" placeholder="如 粉色蝴蝶结" /></el-form-item>
        <el-form-item label="编码 item_code"><el-input v-model="form.item_code" placeholder="如 bow_pink" /></el-form-item>
        <el-form-item label="分类">
          <el-select v-model="form.category" style="width: 220px">
            <el-option label="服装 outfit" value="outfit" />
            <el-option label="头饰 headwear" value="headwear" />
            <el-option label="项圈 collar" value="collar" />
            <el-option label="背景 background" value="background" />
            <el-option label="道具 prop" value="prop" />
            <el-option label="节日限定 limited" value="limited" />
          </el-select>
        </el-form-item>
        <el-form-item label="GLB 槽位 slot"><el-input v-model="form.slot" placeholder="headwear / outfit / collar / prop / background" /></el-form-item>
        <el-form-item label="积分价"><el-input-number v-model="form.price_points" :min="0" :step="10" /></el-form-item>
        <el-form-item label="预览 emoji"><el-input v-model="form.emoji" placeholder="🎀（正式版为商品预览图/GLB）" /></el-form-item>
        <el-form-item label="资源 URL"><el-input v-model="form.asset_url" placeholder="GLB/预览图地址（可空）" /></el-form-item>
        <el-form-item label="节日限定"><el-switch v-model="form.is_limited" /></el-form-item>
        <el-form-item label="上架时间"><el-input v-model="form.on_sale_at" placeholder="2026-12-01T00:00:00+08:00（留空=立即）" /></el-form-item>
        <el-form-item label="下架时间"><el-input v-model="form.off_sale_at" placeholder="2026-12-26T00:00:00+08:00（留空=长期）" /></el-form-item>
        <el-form-item label="上架"><el-switch v-model="form.enabled" /></el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dialog = false">取消</el-button>
        <el-button type="primary" @click="save">保存</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { api } from '../api/client'

const list = ref<any[]>([])
const catFilter = ref('')
const dialog = ref(false)
const form: any = reactive({
  id: 0, name: '', item_code: '', category: 'headwear', slot: 'headwear',
  price_points: 150, emoji: '🎀', asset_url: '', is_limited: false,
  on_sale_at: '', off_sale_at: '', enabled: true,
})
const filtered = computed(() => list.value.filter((i) => !catFilter.value || i.category === catFilter.value))

const demo = [
  { id: 1, item_code: 'bow_pink', name: '粉色蝴蝶结', category: 'headwear', slot: 'headwear', price_points: 150, emoji: '🎀', is_limited: false, enabled: true },
  { id: 3, item_code: 'xmas_hat', name: '圣诞帽（限定）', category: 'limited', slot: 'headwear', price_points: 800, emoji: '🎅', is_limited: true, on_sale_at: '2026-12-01T00:00:00+08:00', off_sale_at: '2026-12-26T00:00:00+08:00', enabled: true },
  { id: 4, item_code: 'sweater_cream', name: '奶油毛衣', category: 'outfit', slot: 'outfit', price_points: 260, emoji: '🧶', is_limited: false, enabled: true },
]

async function load() {
  try {
    const d: any = await api.shopItems()
    list.value = d.items || []
  } catch {
    list.value = demo
    ElMessage.warning('后端未连接，当前为演示数据')
  }
}
function openCreate() {
  Object.assign(form, { id: 0, name: '', item_code: '', category: 'headwear', slot: 'headwear', price_points: 150, emoji: '🎀', asset_url: '', is_limited: false, on_sale_at: '', off_sale_at: '', enabled: true })
  dialog.value = true
}
function openEdit(row: any) { Object.assign(form, { ...row }); dialog.value = true }
async function save() {
  try { await api.saveShopItem({ ...form }); ElMessage.success('商品已保存') }
  catch { ElMessage.warning('后端未连接，演示模式未保存') }
  dialog.value = false
  await load()
}
async function offShelf(row: any) {
  try { await api.deleteShopItem(row.id); ElMessage.success('已下架') } catch { ElMessage.warning('后端未连接，演示模式未生效') }
  await load()
}
onMounted(load)
</script>
