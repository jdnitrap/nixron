// Nixron dashboard - Vue 3 app bundled locally
// This is a temporary bundle; real build uses Vite for proper tree-shaking/minification

(async function() {
  // Dynamic import Vue from jsdelivr CDN (cached locally by browser)
  // In production, Vite build will bundle this completely
  const { createApp, ref, onMounted, computed } = await import('https://cdn.jsdelivr.net/npm/vue@3.3.11/+esm');

  createApp({
    template: `
      <div class="app">
        <header class="header">
          <div class="container">
            <h1>🐧 Nixron Dashboard</h1>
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

          <!-- Apps tab -->
          <div v-if="currentTab === 'Apps'" class="tab-content">
            <h2>App Store</h2>
            <div class="grid">
              <div v-for="app in catalog" :key="app.id" class="card">
                <h3>{{ app.name }}</h3>
                <p class="meta">{{ app.category }} • {{ app.id }}</p>
                <p>{{ app.description }}</p>
                <button v-if="!isInstalled(app.id)" @click="installApp(app)" class="primary" style="width: 100%;">Install</button>
                <button v-else @click="removeApp(app.id)" class="danger" style="width: 100%;">Remove</button>
              </div>
            </div>
          </div>

          <!-- Installed apps tab -->
          <div v-if="currentTab === 'Installed'" class="tab-content">
            <h2>Installed Apps</h2>
            <div v-if="Object.keys(state.apps).length === 0" class="loading">No apps installed yet</div>
            <table v-else>
              <thead>
                <tr>
                  <th>App</th>
                  <th>Subdomain</th>
                  <th>Runtime</th>
                  <th>Status</th>
                  <th>Action</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="(app, id) in state.apps" :key="id">
                  <td><strong>{{ id }}</strong></td>
                  <td><a :href="'https://' + app.subdomain + '.' + domain" target="_blank">{{ app.subdomain }}</a></td>
                  <td>{{ app.runtime }}</td>
                  <td><span class="status" :class="statusClass(app.status)">{{ app.status }}</span></td>
                  <td><button @click="removeApp(id)" class="danger">Remove</button></td>
                </tr>
              </tbody>
            </table>
          </div>

          <!-- Users tab -->
          <div v-if="currentTab === 'Users'" class="tab-content">
            <h2>Users</h2>
            <div style="margin-bottom: 20px;">
              <div class="form-group">
                <label>Email:</label>
                <input v-model="newUserEmail" type="email" placeholder="user@example.com" style="width: 300px;">
                <button @click="addUser" class="primary" style="margin-left: 10px;">Add User</button>
              </div>
            </div>
            <table>
              <thead>
                <tr>
                  <th>Email</th>
                  <th>Name</th>
                  <th>Role</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="user in state.users" :key="user.id">
                  <td>{{ user.email }}</td>
                  <td>{{ user.name }}</td>
                  <td>{{ user.role }}</td>
                  <td>{{ user.enabled ? '✓ Active' : '✗ Disabled' }}</td>
                </tr>
              </tbody>
            </table>
          </div>

          <!-- Mail tab -->
          <div v-if="currentTab === 'Mail'" class="tab-content">
            <h2>Mail Configuration</h2>
            <div class="card">
              <label>
                <input v-model="state.mail.enabled" type="checkbox" @change="saveMail"> Enable Mail
              </label>
              <div v-if="state.mail.enabled" style="margin-top: 15px;">
                <div class="form-group">
                  <label>Domains (one per line):</label>
                  <textarea v-model="mailDomains" rows="4"></textarea>
                </div>
                <button @click="saveMail" class="primary">Save</button>
              </div>
              <p style="margin-top: 15px; color: #666;">Status: <strong>{{ state.mail.status }}</strong></p>
            </div>
          </div>

          <!-- Identity tab -->
          <div v-if="currentTab === 'Identity'" class="tab-content">
            <h2>Identity & SSO</h2>
            <div class="card">
              <label>
                <input v-model="state.identity.enabled" type="checkbox" @change="saveIdentity"> Enable Identity/SSO
              </label>
              <div v-if="state.identity.enabled" style="margin-top: 15px;">
                <div class="form-group">
                  <label>OIDC Issuer:</label>
                  <input v-model="state.identity.oidcIssuer" type="text" style="width: 100%;">
                </div>
                <label>
                  <input v-model="state.identity.require2FA" type="checkbox"> Require 2FA
                </label>
                <div style="margin-top: 15px;">
                  <button @click="saveIdentity" class="primary">Save</button>
                </div>
              </div>
              <p style="margin-top: 15px; color: #666;">Status: <strong>{{ state.identity.status }}</strong></p>
            </div>
          </div>

          <!-- Backups tab -->
          <div v-if="currentTab === 'Backups'" class="tab-content">
            <h2>Backups</h2>
            <button @click="requestBackup" class="primary" style="margin-bottom: 20px;">Request Backup Now</button>
            <div v-if="state.backup.length === 0" class="loading">No backup sites configured</div>
            <table v-else>
              <thead>
                <tr>
                  <th>Name</th>
                  <th>Type</th>
                  <th>Schedule</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="site in state.backup" :key="site.name">
                  <td>{{ site.name }}</td>
                  <td>{{ site.type }}</td>
                  <td>{{ site.schedule }}</td>
                </tr>
              </tbody>
            </table>
          </div>

          <!-- Events tab -->
          <div v-if="currentTab === 'Events'" class="tab-content">
            <h2>Recent Events</h2>
            <div v-if="events.length === 0" class="loading">No events yet</div>
            <table v-else>
              <thead>
                <tr>
                  <th>Time</th>
                  <th>Level</th>
                  <th>Message</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="(evt, i) in events.slice().reverse()" :key="i">
                  <td style="font-size: 12px;">{{ evt.time }}</td>
                  <td><span class="status" :class="'status-' + evt.level">{{ evt.level }}</span></td>
                  <td>{{ evt.message }}</td>
                </tr>
              </tbody>
            </table>
          </div>

          <!-- Status tab -->
          <div v-if="currentTab === 'Status'" class="tab-content">
            <h2>Platform Status</h2>
            <div class="grid">
              <div class="card">
                <h3>Overview</h3>
                <p><strong>Domain:</strong> {{ domain }}</p>
                <p><strong>Apps Installed:</strong> {{ Object.keys(state.apps).length }}</p>
                <p><strong>Users:</strong> {{ state.users?.length || 0 }}</p>
                <p><strong>Mail:</strong> <span class="status" :class="state.mail.enabled ? 'ok' : 'error'">{{ state.mail.status }}</span></p>
                <p><strong>Identity:</strong> <span class="status" :class="state.identity.enabled ? 'ok' : 'error'">{{ state.identity.status }}</span></p>
              </div>
              <div class="card">
                <h3>API Health</h3>
                <p><strong>Status:</strong> <span class="status ok">Connected</span></p>
                <p><strong>Catalog:</strong> {{ catalog.length }} apps available</p>
                <p><strong>Version:</strong> {{ version }}</p>
              </div>
            </div>
          </div>
        </div>
      </div>
    `,

    setup() {
      const currentTab = ref('Status')
      const tabs = ['Status', 'Apps', 'Installed', 'Users', 'Mail', 'Identity', 'Backups', 'Events']

      const error = ref('')
      const success = ref('')
      const catalog = ref([])
      const state = ref({
        apps: {},
        users: [],
        backup: [],
        mail: { enabled: false, domains: [], status: 'module' },
        identity: { enabled: false, oidcIssuer: '', require2FA: false, status: 'module' }
      })
      const events = ref([])
      const domain = ref('example.com')
      const version = ref('0.3.0')
      const newUserEmail = ref('')
      const mailDomains = ref('')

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
          mailDomains.value = (state.value.mail?.domains || []).join('\n')
        } catch (e) {
          error.value = `Failed to load state: ${e.message}`
        }
      }

      const fetchInfo = async () => {
        try {
          const res = await fetch('/api/info')
          const info = await res.json()
          domain.value = info.domain
          version.value = info.version
        } catch (e) {
          console.error('Failed to load info:', e)
        }
      }

      const fetchEvents = async () => {
        try {
          const res = await fetch('/api/events')
          events.value = await res.json()
        } catch (e) {
          console.error('Failed to load events:', e)
        }
      }

      const isInstalled = (appId) => appId in state.value.apps

      const statusClass = (status) => {
        if (status === 'desired' || status === 'pending') return 'pending'
        if (status === 'running' || status === 'active' || status === 'recorded') return 'ok'
        return 'error'
      }

      const installApp = async (app) => {
        try {
          const res = await fetch('/api/apps', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
              id: app.id,
              subdomain: app.defaultSubdomain,
              runtime: app.defaultRuntime || 'nixos-container',
              enabled: true,
              status: 'desired'
            })
          })
          if (!res.ok) throw new Error(await res.text())
          success.value = `${app.name} installed`
          setTimeout(() => { success.value = '' }, 2000)
          await fetchState()
        } catch (e) {
          error.value = `Install failed: ${e.message}`
        }
      }

      const removeApp = async (appId) => {
        if (!confirm(`Remove ${appId}?`)) return
        try {
          const res = await fetch(`/api/apps/${appId}`, { method: 'DELETE' })
          if (!res.ok) throw new Error(await res.text())
          success.value = `${appId} removed`
          setTimeout(() => { success.value = '' }, 2000)
          await fetchState()
        } catch (e) {
          error.value = `Remove failed: ${e.message}`
        }
      }

      const addUser = async () => {
        if (!newUserEmail.value) return
        try {
          const res = await fetch('/api/users', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
              id: newUserEmail.value,
              email: newUserEmail.value,
              name: newUserEmail.value,
              role: 'user',
              enabled: true,
              apps: []
            })
          })
          if (!res.ok) throw new Error(await res.text())
          newUserEmail.value = ''
          success.value = 'User added'
          setTimeout(() => { success.value = '' }, 2000)
          await fetchState()
        } catch (e) {
          error.value = `Add user failed: ${e.message}`
        }
      }

      const saveMail = async () => {
        try {
          const domains = mailDomains.value.split('\n').filter(d => d.trim())
          const res = await fetch('/api/mail', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
              enabled: state.value.mail.enabled,
              domains: domains,
              status: state.value.mail.status
            })
          })
          if (!res.ok) throw new Error(await res.text())
          success.value = 'Mail config saved'
          setTimeout(() => { success.value = '' }, 2000)
          await fetchState()
        } catch (e) {
          error.value = `Save failed: ${e.message}`
        }
      }

      const saveIdentity = async () => {
        try {
          const res = await fetch('/api/identity', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(state.value.identity)
          })
          if (!res.ok) throw new Error(await res.text())
          success.value = 'Identity config saved'
          setTimeout(() => { success.value = '' }, 2000)
          await fetchState()
        } catch (e) {
          error.value = `Save failed: ${e.message}`
        }
      }

      const requestBackup = async () => {
        try {
          const res = await fetch('/api/backups/request', { method: 'POST' })
          if (!res.ok) throw new Error(await res.text())
          success.value = 'Backup requested'
          setTimeout(() => { success.value = '' }, 2000)
          await fetchEvents()
        } catch (e) {
          error.value = `Backup request failed: ${e.message}`
        }
      }

      onMounted(async () => {
        await Promise.all([fetchInfo(), fetchCatalog(), fetchState(), fetchEvents()])
        setInterval(fetchEvents, 15000) // Poll every 15s
      })

      return {
        currentTab, tabs, error, success, catalog, state, events, domain, version,
        isInstalled, statusClass, installApp, removeApp, addUser, newUserEmail,
        saveMail, mailDomains, saveIdentity, requestBackup
      }
    }
  }).mount('#app')
})().catch(err => {
  console.error('App failed to load:', err)
  document.getElementById('app').innerHTML = '<h1>Error loading app</h1><p>' + err.message + '</p>'
})
