import { createRouter, createWebHistory } from 'vue-router'

const routes = [
  { path: '/login', name: 'login', component: () => import('../views/LoginView.vue'), meta: { public: true } },
  {
    path: '/',
    component: () => import('../layouts/AdminLayout.vue'),
    redirect: '/dashboard',
    children: [
      { path: 'dashboard', component: () => import('../views/DashboardView.vue') },
      { path: 'ai/models', component: () => import('../views/AiModelsView.vue') },
      { path: 'ai/personas', component: () => import('../views/PersonasView.vue') },
      { path: 'ai/safety', component: () => import('../views/SafetyView.vue') },
      { path: 'shop/items', component: () => import('../views/ShopItemsView.vue') },
      { path: 'festival', component: () => import('../views/FestivalView.vue') },
      { path: 'users', component: () => import('../views/UsersView.vue') },
      { path: 'points/rules', component: () => import('../views/PointRulesView.vue') },
      { path: 'conversations', component: () => import('../views/ConversationsView.vue') },
      { path: 'system/settings', component: () => import('../views/SystemSettingsView.vue') },
    ],
  },
]

const router = createRouter({
  history: createWebHistory(),
  routes,
})

router.beforeEach((to) => {
  const token = localStorage.getItem('pawmi_admin_token')
  if (!to.meta.public && !token) return '/login'
  if (to.path === '/login' && token) return '/dashboard'
  return true
})

export default router
