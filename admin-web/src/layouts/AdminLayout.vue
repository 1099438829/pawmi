<template>
  <el-container style="min-height: 100vh">
    <el-aside width="230px" style="background: #232a4d">
      <div class="logo">🐾 Pawmi 帕米<span>运营后台</span></div>
      <el-menu
        :default-active="$route.path"
        router
        background-color="#232a4d"
        text-color="#c9cee8"
        active-text-color="#fff7ee"
        style="border-right: none"
      >
        <el-menu-item index="/dashboard">
          <el-icon><DataAnalysis /></el-icon><span>概览 Dashboard</span>
        </el-menu-item>
        <el-menu-item index="/ai/models">
          <el-icon><Cpu /></el-icon><span>AI 模型配置</span>
        </el-menu-item>
        <el-menu-item index="/ai/personas">
          <el-icon><MagicStick /></el-icon><span>人设提示词库</span>
        </el-menu-item>
        <el-menu-item index="/ai/safety">
          <el-icon><Warning /></el-icon><span>安全与审核</span>
        </el-menu-item>
        <el-menu-item index="/shop/items">
          <el-icon><ShoppingBag /></el-icon><span>商品管理</span>
        </el-menu-item>
        <el-menu-item index="/festival">
          <el-icon><Calendar /></el-icon><span>节日活动</span>
        </el-menu-item>
        <el-menu-item index="/users">
          <el-icon><User /></el-icon><span>用户与宠物</span>
        </el-menu-item>
        <el-menu-item index="/points/rules">
          <el-icon><Coin /></el-icon><span>积分规则</span>
        </el-menu-item>
        <el-menu-item index="/conversations">
          <el-icon><ChatDotRound /></el-icon><span>对话抽检</span>
        </el-menu-item>
        <el-menu-item index="/system/settings">
          <el-icon><Setting /></el-icon><span>系统设置</span>
        </el-menu-item>
      </el-menu>
      <div class="side-note">接口：Go :8080<br />AI 未配 Key 时为演示回复</div>
    </el-aside>
    <el-container>
      <el-header style="background: #fffdf8; border-bottom: 1px solid #ede0c8; display: flex; align-items: center; justify-content: space-between">
        <b style="font-size: 16px">🐾 3D 虚拟宠物陪伴 · 运营中枢</b>
        <div style="display: flex; align-items: center; gap: 12px">
          <span style="font-size: 13px; color: #9a8f77">{{ auth.username || 'admin' }}</span>
          <el-button size="small" @click="logout">退出登录</el-button>
        </div>
      </el-header>
      <el-main>
        <router-view />
      </el-main>
    </el-container>
  </el-container>
</template>

<script setup lang="ts">
import {
  DataAnalysis, Cpu, MagicStick, Warning, ShoppingBag,
  Calendar, User, Coin, ChatDotRound, Setting,
} from '@element-plus/icons-vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '../stores/auth'

const router = useRouter()
const auth = useAuthStore()
function logout() {
  auth.logout()
  router.push('/login')
}
</script>

<style scoped>
.logo {
  color: #fff7ee;
  font-size: 19px;
  font-weight: 800;
  padding: 20px 18px 14px;
  letter-spacing: 0.5px;
}
.logo span {
  display: block;
  font-size: 11px;
  font-weight: 400;
  color: #9aa3c7;
  margin-top: 4px;
  letter-spacing: 4px;
}
.side-note {
  color: #7c86ad;
  font-size: 11.5px;
  line-height: 1.7;
  padding: 16px 20px;
}
</style>
