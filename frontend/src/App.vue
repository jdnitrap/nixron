<template>
  <div class="app">
    <header class="header">
      <div class="container">
        <h1>🐧 Nixron</h1>
        <div class="nav">
          <button
            v-for="tab in tabs"
            :key="tab"
            :class="{ active: currentTab === tab }"
            @click="currentTab = tab">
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
          <div v-for="app in catalog" :key="app.id" class="card">
            <h3>{{ app.name }}</h3>
            <p>{{ app.id }}</p>
            <p class="meta">{{ app.category }}</p>
            <button
              v-if="!isInstalled(app.id)"
              @click="installApp(app)"
              class="primary">
              Install
            </button>
            <button
              v-else
              @click="removeApp(app.id)"
              style="background: #dc3545; color: white; border-color: #dc3545;">
              Remove
            </button>
          </div>
        </div>
      </div>

      <div v-if="currentTab === 'Installed'" class="tab-content">
        <h2>Installed Apps</h2>
        <div v-if="Object.keys(state.apps).length === 0" class="loading">
          No apps installed yet.
        </div>
        <table v-else>
          <thead>
            <tr>
              <th>Name</th>
              <th>Subdomain</th>
              <th>Runtime</th>
              <th>Status</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="(app, id) in state.apps" :key="id">
              <td>{{ id }}</td>
              <td><a :href="'https://' + app.subdomain + '.' + domain" target="_blank">{{ app.subdomain }}</a></td>
              <td>{{ app.runtime }}</td>
              <td><span class="status" :class="statusClass(app.status)">{{ app.status }}</span></td>
              <td><button @click="removeApp(id)" style="background: #dc3545; color: white; border-color: #dc3545;">Remove</button></td>
            </tr>
          </tbody>
        </table>
      </div>

      <div v-if="currentTab === 'Users'" class="tab-content">
        <h2>Users</h2>
        <div style="margin-bottom: 20px;">
          <input v-model="newUserEmail" type="email" placeholder="user@example.com">
          <button @click="addUser" class="primary">Add User</button>
        </div>
        <table>
          <thead>
            <tr>
              <th>Email</th>
              <th>Name</th>
              <th>Role</th>
              <th>Enabled</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="user in state.users" :key="user.id">
              <td>{{ user.email }}</td>
              <td>{{ user.name }}</td>
              <td>{{ user.role }}</td>
              <td>{{ user.enabled ? '✓' : '✗' }}</td>
            </tr>
          </tbody>
        </table>
      </div>

      <div v-if="currentTab === 'Mail'" class="tab-content">
        <h2>Mail Configuration</h2>
        <div class="card">
          <label>
            <input v-model="state.mail.enabled" type="checkbox"> Enable Mail
          </label>
          <div v-if="state.mail.enabled" style="margin-top: 10px;">
            <p>Domains:</p>
            <textarea v-model="mailDomains" rows="3"></textarea>
            <button @click="saveMail" class="primary" style="margin-top: 10px;">Save</button>
          </div>
          <p style="margin-top: 10px; color: #666;">Status: {{ state.mail.status }}</p>
        </div>
      </div>

      <div v-if="currentTab === 'Identity'" class="tab-content">
        <h2>Identity & SSO</h2>
        <div class="card">
          <label>
            <input v-model="state.identity.enabled" type="checkbox"> Enable Identity
          </label>
          <div v-if="state.identity.enabled" style="margin-top: 10px;">
            <label>OIDC Issuer:</label>
            <input v-model="state.identity.oidcIssuer" type="text" style="width: 100%; margin-top: 5px;">
            <label style="margin-top: 10px;">
              <input v-model="state.identity.require2FA" type="checkbox"> Require 2FA
            </label>
            <button @click="saveIdentity" class="primary" style="margin-top: 10px;">Save</button>
          </div>
          <p style="margin-top: 10px; color: #666;">Status: {{ state.identity.status }}</p>
        </div>
      </div>

      <div v-if="currentTab === 'Backups'" class="tab-content">
        <h2>Backups</h2>
        <button @click="requestBackup" class="primary" style="margin-bottom: 20px;">Request Backup Now</button>
        <div v-if="state.backup.length === 0" class="loading">
          No backup sites configured.
        </div>
        <table v-else>
          <thead>
            <tr>
              <th>Name</th>
              <th>Type</th>
              <th>Path</th>
              <th>Schedule</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="site in state.backup" :key="site.name">
              <td>{{ site.name }}</td>
              <td>{{ site.type }}</td>
              <td>{{ site.path }}</td>
              <td>{{ site.schedule }}</td>
            </tr>
          </tbody>
        </table>
      </div>

      <div v-if="currentTab === 'Events'" class="tab-content">
        <h2>Recent Events</h2>
        <div v-if="events.length === 0" class="loading">
          No events yet.
        </div>
        <table v-else>
          <thead>
            <tr>
              <th>Time</th>
              <th>Level</th>
              <th>Message</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="(evt, i) in events" :key="i">
              <td style="font-size: 12px;">{{ evt.time }}</td>
              <td><span class="status" :class="'status-' + evt.level">{{ evt.level }}</span></td>
              <td>{{ evt.message }}</td>
            </tr>
          </tbody>
        </table>
      </div>

      <div v-if="currentTab === 'Status'" class="tab-content">
        <h2>Status & Auth</h2>
        <div class="card">
          <label>API Token (required for mutations)</label>
          <div style="display: flex; gap: 10px; margin-top: 10px;">
            <input
              v-model="apiToken"
              type="password"
              placeholder="Paste token from /var/lib/nixron/secrets/api-token"
              style="flex: 1;">
            <button @click="saveToken" class="primary">Save</button>
          </div>
          <p style="margin-top: 10px; font-size: 12px; color: #666;">
            Token is stored in browser localStorage. Find it on the server at: <code>/var/lib/nixron/secrets/api-token</code>
          </p>
          <p style="margin-top: 10px; color: #666;">
            Token saved: {{ apiToken ? '✓' : '✗' }}
          </p>
        </div>
      </div>
    </div>
  </div>
</template>

<script>
import { ref, onMounted } from 'vue'

export default {
  setup() {
    const currentTab = ref('Apps')
    const tabs = ['Apps', 'Installed', 'Users', 'Mail', 'Identity', 'Backups', 'Events', 'Status']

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
    const newUserEmail = ref('')
    const mailDomains = ref('')
    const apiToken = ref(localStorage.getItem('nixron_api_token') || '')

    function saveToken() {
      if (apiToken.value) {
        localStorage.setItem('nixron_api_token', apiToken.value)
        success.value = 'Token saved to browser'
        setTimeout(() => { success.value = '' }, 2000)
      } else {
        localStorage.removeItem('nixron_api_token')
      }
    }

    function getAuthHeaders() {
      const headers = { 'Content-Type': 'application/json' }
      if (apiToken.value) {
        headers['Authorization'] = `Bearer ${apiToken.value}`
      }
      return headers
    }

    async function fetchCatalog() {
      try {
        const res = await fetch('/api/catalog')
        const data = await res.json()
        catalog.value = data.apps || []
      } catch (e) {
        error.value = 'Failed to load catalog: ' + e.message
      }
    }

    async function fetchState() {
      try {
        const res = await fetch('/api/state')
        state.value = await res.json()
        mailDomains.value = (state.value.mail?.domains || []).join('\n')
      } catch (e) {
        error.value = 'Failed to load state: ' + e.message
      }
    }

    async function fetchEvents() {
      try {
        const res = await fetch('/api/events')
        events.value = await res.json()
      } catch (e) {
        console.error('Failed to load events:', e)
      }
    }

    async function fetchInfo() {
      try {
        const res = await fetch('/api/info')
        const info = await res.json()
        domain.value = info.domain
      } catch (e) {
        console.error('Failed to load info:', e)
      }
    }

    function isInstalled(appId) {
      return appId in state.value.apps
    }

    function statusClass(status) {
      if (status === 'desired' || status === 'pending') return 'pending'
      if (status === 'running' || status === 'active') return 'ok'
      return 'error'
    }

    async function installApp(app) {
      try {
        const res = await fetch('/api/apps', {
          method: 'POST',
          headers: getAuthHeaders(),
          body: JSON.stringify({
            id: app.id,
            subdomain: app.defaultSubdomain,
            runtime: app.defaultRuntime || 'nixos-container',
            enabled: true,
            status: 'desired'
          })
        })
        if (res.status === 401) {
          error.value = 'Unauthorized: Please paste your API token in the Status tab'
          currentTab.value = 'Status'
          return
        }
        if (!res.ok) throw new Error(await res.text())
        success.value = `App ${app.name} installed`
        setTimeout(() => { success.value = '' }, 3000)
        await fetchState()
      } catch (e) {
        error.value = 'Install failed: ' + e.message
      }
    }

    async function removeApp(appId) {
      if (!confirm(`Remove app ${appId}?`)) return
      try {
        const res = await fetch(`/api/apps/${appId}`, {
          method: 'DELETE',
          headers: getAuthHeaders()
        })
        if (res.status === 401) {
          error.value = 'Unauthorized: Please paste your API token in the Status tab'
          currentTab.value = 'Status'
          return
        }
        if (!res.ok) throw new Error(await res.text())
        success.value = `App ${appId} removed`
        setTimeout(() => { success.value = '' }, 3000)
        await fetchState()
      } catch (e) {
        error.value = 'Remove failed: ' + e.message
      }
    }

    async function addUser() {
      if (!newUserEmail.value) return
      try {
        const res = await fetch('/api/users', {
          method: 'POST',
          headers: getAuthHeaders(),
          body: JSON.stringify({
            id: newUserEmail.value,
            email: newUserEmail.value,
            name: newUserEmail.value,
            role: 'user',
            enabled: true,
            apps: []
          })
        })
        if (res.status === 401) {
          error.value = 'Unauthorized: Please paste your API token in the Status tab'
          currentTab.value = 'Status'
          return
        }
        if (!res.ok) throw new Error(await res.text())
        newUserEmail.value = ''
        success.value = 'User added'
        setTimeout(() => { success.value = '' }, 3000)
        await fetchState()
      } catch (e) {
        error.value = 'Add user failed: ' + e.message
      }
    }

    async function saveMail() {
      try {
        const domains = mailDomains.value.split('\n').filter(d => d.trim())
        const res = await fetch('/api/mail', {
          method: 'POST',
          headers: getAuthHeaders(),
          body: JSON.stringify({
            enabled: state.value.mail.enabled,
            domains: domains,
            status: state.value.mail.status
          })
        })
        if (res.status === 401) {
          error.value = 'Unauthorized: Please paste your API token in the Status tab'
          currentTab.value = 'Status'
          return
        }
        if (!res.ok) throw new Error(await res.text())
        success.value = 'Mail config saved'
        setTimeout(() => { success.value = '' }, 3000)
        await fetchState()
      } catch (e) {
        error.value = 'Save failed: ' + e.message
      }
    }

    async function saveIdentity() {
      try {
        const res = await fetch('/api/identity', {
          method: 'POST',
          headers: getAuthHeaders(),
          body: JSON.stringify(state.value.identity)
        })
        if (res.status === 401) {
          error.value = 'Unauthorized: Please paste your API token in the Status tab'
          currentTab.value = 'Status'
          return
        }
        if (!res.ok) throw new Error(await res.text())
        success.value = 'Identity config saved'
        setTimeout(() => { success.value = '' }, 3000)
        await fetchState()
      } catch (e) {
        error.value = 'Save failed: ' + e.message
      }
    }

    async function requestBackup() {
      try {
        const res = await fetch('/api/backups/request', {
          method: 'POST',
          headers: getAuthHeaders()
        })
        if (res.status === 401) {
          error.value = 'Unauthorized: Please paste your API token in the Status tab'
          currentTab.value = 'Status'
          return
        }
        if (!res.ok) throw new Error(await res.text())
        success.value = 'Backup requested'
        setTimeout(() => { success.value = '' }, 3000)
        await fetchEvents()
      } catch (e) {
        error.value = 'Backup request failed: ' + e.message
      }
    }

    onMounted(async () => {
      await Promise.all([fetchInfo(), fetchCatalog(), fetchState(), fetchEvents()])
      setInterval(fetchEvents, 10000)
    })

    return {
      currentTab, tabs, error, success, catalog, state, events, domain,
      isInstalled, statusClass, installApp, removeApp, addUser, newUserEmail,
      saveMail, mailDomains, saveIdentity, requestBackup, apiToken, saveToken
    }
  }
}
</script>

<style scoped>
.app { min-height: 100vh; }
.header { background: white; border-bottom: 1px solid #eee; }
.nav { display: flex; gap: 20px; }
.nav button { background: none; border: none; cursor: pointer; color: #666; padding-bottom: 10px; border-bottom: 2px solid transparent; }
.nav button:hover { color: #333; }
.nav button.active { color: #0066cc; border-bottom-color: #0066cc; }
.tab-content { margin-top: 20px; }
.tab-content h2 { margin-bottom: 20px; }
.meta { font-size: 12px; color: #999; }
textarea { width: 100%; padding: 8px; border: 1px solid #ccc; border-radius: 4px; font-family: monospace; }
.status-info { background: #d1ecf1; color: #0c5460; }
.status-error { background: #f8d7da; color: #721c24; }
</style>
