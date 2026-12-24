import axios from 'axios'

const http = axios.create({ baseURL: '/api/v1/admin', timeout: 15000 })

http.interceptors.request.use((config) => {
  const token = localStorage.getItem('pawmi_admin_token')
  if (token) config.headers.Authorization = `Bearer ${token}`
  return config
})

http.interceptors.response.use(
  (res) => res,
  (err) => {
    if (err?.response?.status === 401 && location.pathname !== '/login') {
      localStorage.removeItem('pawmi_admin_token')
      location.href = '/login'
    }
    return Promise.reject(err)
  },
)

export const api = {
  // 登录 / 概览
  login: (username: string, password: string) =>
    http.post('/login', { username, password }).then((r) => r.data),
  dashboard: () => http.get('/dashboard').then((r) => r.data),

  // AI 配置
  models: () => http.get('/ai-models').then((r) => r.data),
  saveModel: (body: any) => http.post('/ai-models', body).then((r) => r.data),
  configs: () => http.get('/ai-configs').then((r) => r.data),
  saveConfig: (body: any) => http.post('/ai-configs', body).then((r) => r.data),

  // 人设库
  personas: () => http.get('/personas').then((r) => r.data),
  // 后端按 persona_code upsert：新建与编辑共用 POST
  savePersona: (body: any) => http.post('/personas', body).then((r) => r.data),
  createPersona: (body: any) => http.post('/personas', body).then((r) => r.data),
  disablePersona: (code: string) => http.delete(`/personas/${code}`).then((r) => r.data),
  importPersonasRaw: (text: string) =>
    http.post('/personas/import', text, { headers: { 'Content-Type': 'text/plain' } }).then((r) => r.data),
  testChat: (code: string, message: string) =>
    http.post(`/personas/${code}/test-chat`, { message }).then((r) => r.data),

  // 安全与审核
  safetyWords: () => http.get('/safety-words').then((r) => r.data),
  saveSafetyWord: (body: any) => http.post('/safety-words', body).then((r) => r.data),
  deleteSafetyWord: (id: number) => http.delete(`/safety-words/${id}`).then((r) => r.data),
  flaggedMessages: () => http.get('/messages/flagged').then((r) => r.data),

  // 商品
  shopItems: () => http.get('/shop-items').then((r) => r.data),
  saveShopItem: (body: any) => http.post('/shop-items', body).then((r) => r.data),
  deleteShopItem: (id: number) => http.delete(`/shop-items/${id}`).then((r) => r.data),

  // 节日
  templates: () => http.get('/festival-templates').then((r) => r.data),
  saveTemplate: (body: any) => http.post('/festival-templates', body).then((r) => r.data),
  holidays: () => http.get('/holiday-calendar').then((r) => r.data),
  saveHoliday: (body: any) => http.post('/holiday-calendar', body).then((r) => r.data),
  importHolidays: (body: any) => http.post('/holiday-calendar/import', body).then((r) => r.data),
  festivalScan: () => http.post('/festival/scan', {}).then((r) => r.data),

  // 用户 / 积分 / 对话 / 规则 / 设置
  users: () => http.get('/users').then((r) => r.data),
  setUserStatus: (id: number, status: string) =>
    http.patch(`/users/${id}/status`, { status }).then((r) => r.data),
  ledger: () => http.get('/points/ledger').then((r) => r.data),
  rules: () => http.get('/point-rules').then((r) => r.data),
  saveRule: (code: string, body: any) => http.put(`/point-rules/${code}`, body).then((r) => r.data),
  conversations: () => http.get('/conversations').then((r) => r.data),
  settings: () => http.get('/system-settings').then((r) => r.data),
  saveSettings: (body: any) => http.put('/system-settings', body).then((r) => r.data),
}
