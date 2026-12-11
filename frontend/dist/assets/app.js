import { createApp, ref, onMounted } from 'https://unpkg.com/vue@3.3.11/dist/vue.esm-browser.prod.js'

const app = createApp({
  template: `
    <div class="app">
      <header class="header">
        <div class="container">
          <h1>🐧 Nixron</h1>
          <div class="nav">
            <button v-for="tab in tabs" :key="tab" :class="{ active: currentTab === tab }" @click="currentTab = tab">
              {{ tab }}
            </button>
          </div>
        </div>
      </header>
      <div class="container">
        <div v-if="error" class="error">{{ error }}</div>
        <div v-if="success" class="success">{{ success }}</div>

        <div v-if="currentTab === 'Apps'" class="tab-content">
          <h2>App Store</h2>
          <div class="grid">
            <div v-for="a in catalog" :key="a.id" class="card">
              <h3>{{ a.name }}</h3>
              <p>{{ a.id }}</p>
              <button @click="installApp(a)" class="primary">Install</button>
            </div>
          </div>
        </div>

        <div v-if="currentTab === 'Installed'" class="tab-content">
          <h2>Installed Apps</h2>
          <div v-if="Object.keys(state.apps).length === 0" class="loading">No apps yet</div>
          <table v-else>
            <thead><tr><th>ID</th><th>Subdomain</th><th>Runtime</th><th>Status</th></tr></thead>
            <tbody>
              <tr v-for="(a, id) in state.apps" :key="id">
                <td>{{ id }}</td><td>{{ a.subdomain }}</td><td>{{ a.runtime }}</td>
                <td><span class="status ok">{{ a.status }}</span></td>
              </tr>
            </tbody>
          </table>
        </div>

        <div v-if="currentTab === 'Status'" class="tab-content">
          <h2>Platform Status</h2>
          <div class="card">
            <p><strong>Apps:</strong> {{ Object.keys(state.apps).length }}</p>
            <p><strong>Users:</strong> {{ state.users?.length || 0 }}</p>
            <p><strong>Domain:</strong> {{ domain }}</p>
            <p><strong>API:</strong> <span class="status ok">OK</span></p>
          </div>
        </div>
      </div>
    </div>
  `,
  setup() {
    const currentTab = ref('Apps')
    const tabs = ['Apps', 'Installed', 'Status']
    const error = ref('')
    const success = ref('')
    const catalog = ref([])
    const state = ref({ apps: {}, users: [], mail: {}, identity: {} })
    const domain = ref('example.com')

    const fetchCatalog = async () => {
      try {
        const res = await fetch('/api/catalog')
        const data = await res.json()
        catalog.value = data.apps || []
      } catch (e) {
        error.value = `Failed to load catalog: ${e.message}`
      }
    }

    const fetchState = async () => {
      try {
        const res = await fetch('/api/state')
        state.value = await res.json()
      } catch (e) {
        error.value = `Failed to load state: ${e.message}`
      }
    }

    const fetchInfo = async () => {
      try {
        const res = await fetch('/api/info')
        const info = await res.json()
        domain.value = info.domain
      } catch (e) {
        console.error('Failed to load info:', e)
      }
    }

    const installApp = async (a) => {
      try {
        const res = await fetch('/api/apps', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            id: a.id,
            subdomain: a.defaultSubdomain,
            runtime: a.defaultRuntime || 'nixos-container',
            enabled: true,
            status: 'desired'
          })
        })
        if (!res.ok) throw new Error(await res.text())
        success.value = `App ${a.name} installed`
        setTimeout(() => { success.value = '' }, 2000)
        await fetchState()
      } catch (e) {
        error.value = `Install failed: ${e.message}`
      }
    }

    onMounted(async () => {
      await Promise.all([fetchInfo(), fetchCatalog(), fetchState()])
    })

    return {
      currentTab, tabs, error, success, catalog, state, domain, installApp
    }
  }
})

app.mount('#app')
