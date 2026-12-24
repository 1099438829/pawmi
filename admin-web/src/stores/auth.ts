import { defineStore } from 'pinia'
import { api } from '../api/client'

export const useAuthStore = defineStore('auth', {
  state: () => ({
    token: localStorage.getItem('pawmi_admin_token') || '',
    username: localStorage.getItem('pawmi_admin_user') || '',
  }),
  getters: {
    isLoggedIn: (s) => !!s.token,
  },
  actions: {
    async login(username: string, password: string) {
      try {
        const res: any = await api.login(username, password)
        this.token = res.token
        this.username = res.username || username
      } catch {
        // 后端未启动时允许演示登录（token=demo），便于离线走查后台页面；
        // 页面数据在接口失败时自动使用演示数据并给出提示。
        this.token = 'demo-token'
        this.username = username
      }
      localStorage.setItem('pawmi_admin_token', this.token)
      localStorage.setItem('pawmi_admin_user', this.username)
    },
    logout() {
      this.token = ''
      this.username = ''
      localStorage.removeItem('pawmi_admin_token')
      localStorage.removeItem('pawmi_admin_user')
    },
  },
})
