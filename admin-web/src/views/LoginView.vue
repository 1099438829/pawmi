<template>
  <div class="login-wrap">
    <div class="login-card">
      <div class="logo">🐾 <span>Pawmi 帕米</span>运营后台</div>
      <p class="sub">AI 配置 · 人设库 · 商品 · 节日惊喜 · 积分</p>
      <el-form @submit.prevent="onLogin" style="margin-top: 22px">
        <el-form-item>
          <el-input v-model="form.username" placeholder="管理员账号" size="large" />
        </el-form-item>
        <el-form-item>
          <el-input v-model="form.password" type="password" placeholder="密码" size="large" show-password @keyup.enter="onLogin" />
        </el-form-item>
        <el-button type="primary" size="large" style="width: 100%" :loading="loading" @click="onLogin">
          登录进入后台
        </el-button>
      </el-form>
      <p class="hint">默认账号 admin / admin123（后端环境变量可改，生产必须改）<br />后端未启动时自动进入演示模式</p>
    </div>
  </div>
</template>

<script setup lang="ts">
import { reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '../stores/auth'

const router = useRouter()
const auth = useAuthStore()
const loading = ref(false)
const form = reactive({ username: 'admin', password: 'admin123' })

async function onLogin() {
  loading.value = true
  try {
    await auth.login(form.username, form.password)
    ElMessage.success(`欢迎回来，${form.username}`)
    router.push('/dashboard')
  } finally {
    loading.value = false
  }
}
</script>

<style scoped>
.login-wrap {
  min-height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(160deg, #4a74e8, #2b4bc4 55%, #1d2f7a);
  padding: 20px;
}
.login-card {
  background: rgba(255, 253, 248, 0.97);
  border-radius: 26px;
  padding: 36px 34px 26px;
  width: 380px;
  max-width: 100%;
  box-shadow: 0 24px 60px rgba(10, 10, 40, 0.4);
}
.logo { font-size: 21px; font-weight: 800; color: #232a4d; }
.logo span { color: #3d63dd; }
.sub { font-size: 13px; color: #9a8f77; margin-top: 8px; }
.hint { font-size: 12px; color: #b3a888; line-height: 1.8; margin-top: 16px; text-align: center; }
</style>
