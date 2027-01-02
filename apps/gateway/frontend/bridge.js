// ui.web supplies the window and its allocator. Blood owns the form and actions.
export async function bindGateway(wasm, handle, alloc) {
  const identity = await fetch('/profile.json')
  if (!identity.ok) { location.replace('/'); return }
  const profile = await identity.json()
  const admin = profile.role === 'admin'
  document.body.classList.add(admin ? 'admin' : 'staff')
  document.querySelector('#profile').textContent = (admin ? 'Admin' : 'Staff') + ' · ' + profile.email
  const response = await fetch('/hosts.json')
  if (!response.ok) throw Error('Daftar host tidak dapat dimuat.')
  const bytes = new Uint8Array(await response.arrayBuffer())
  const ptr = alloc(bytes.length)
  try {
    new Uint8Array(wasm.memory.buffer, ptr, bytes.length).set(bytes)
    if (!wasm.gateway_hosts(handle, ptr, bytes.length)) throw Error('Daftar host tidak valid.')
  } finally {
    wasm.blood_free(ptr, bytes.length)
  }

  // Reuse one buffer for the lifetime of this window. A regular form POST
  // preserves the viewer navigation, HTTPS login and same-origin checks.
  const capacity = 4096
  const buffer = alloc(capacity)
  const decoder = new TextDecoder()
  const flush = () => {
    const size = wasm.gateway_request(handle, buffer, capacity)
    if (!size) return
    const { path, ip, name } = JSON.parse(decoder.decode(new Uint8Array(wasm.memory.buffer, buffer, size)))
    const form = document.createElement('form')
    form.method = 'post'
    form.action = path
    for (const [key, value] of Object.entries({ip, name})) {
      const input = document.createElement('input')
      input.type = 'hidden'
      input.name = key
      input.value = value
      form.append(input)
    }
    document.body.append(form)
    form.submit()
    form.remove()
  }

  const nav = document.querySelector('nav')
  const hosts = Object.entries(JSON.parse(decoder.decode(bytes)))
  document.querySelector('#count').textContent = hosts.length
  if (admin) manageUsers(profile, hosts)
  else {
    document.querySelector('#register').inert = true
    document.querySelector('#refresh').onclick = () => location.reload()
    if (!hosts.length) document.querySelector('#assigned p').textContent = 'Belum ada host yang diberikan. Hubungi admin untuk meminta akses.'
  }
  const devices = new Map()
  for (const [ip, name] of hosts) {
    const row = document.querySelector('#row').content.cloneNode(true)
    const label = row.querySelector('span')
    label.textContent = name
    const address = document.createElement('small')
    address.textContent = ip
    label.append(address)
    const select = remove => {
      const data = new TextEncoder().encode(ip)
      if (data.length > capacity) return
      new Uint8Array(wasm.memory.buffer, buffer, data.length).set(data)
      if (wasm.gateway_select(handle, buffer, data.length, remove)) flush()
    }
    const open = row.querySelector('.open')
    open.title = 'Lihat layar ' + name
    open.setAttribute('aria-label', open.title + ' ' + ip)
    open.onclick = () => select(0)
    const wake = row.querySelector('.wake')
    wake.title = 'Bangunkan ' + name
    wake.setAttribute('aria-label', wake.title)
    wake.onclick = async () => {
      wake.disabled = true
      try {
        const res = await fetch('/wake', {method:'POST', body:new URLSearchParams({ip})})
        if (!res.ok) throw Error()
        address.textContent = 'Paket Wake on LAN terkirim'
      } catch {
        address.textContent = 'Gagal mengirim Wake on LAN'
      }
      setTimeout(() => { wake.disabled = false }, 10000)
    }
    devices.set(ip, {open, address, wake})
    const remove = row.querySelector('.remove')
    remove.title = 'Hapus ' + name
    remove.setAttribute('aria-label', remove.title)
    remove.onclick = () => { if (confirm('Hapus ' + name + ' dari daftar host?')) select(1) }
    nav.append(row)
  }
  const states = {checking:'Memeriksa…', online:'Online', offline:'Offline', busy:'Sedang digunakan', changed:'Identitas berubah'}
  async function refreshStatus() {
    if (!document.hidden) {
      try {
        const res = await fetch('/status.json', {cache:'no-store'})
        if (res.status === 401) { location.replace('/'); return }
        if (!res.ok) throw Error()
        const rows = await res.json()
        for (const [slot, {open, address, wake}] of devices) {
          const row = rows[slot]
          wake.hidden = !row?.wake
          if (!wake.disabled || wake.hidden) address.textContent = row ? (row.ip + ' · ' + (states[row.state] || 'Memeriksa…')) : 'Tidak tersedia'
          open.disabled = !row || row.state === 'changed' || row.state === 'busy'
        }
      } catch {
        for (const [slot, {address, wake}] of devices) {
          wake.hidden = true
          address.textContent = slot + ' · Status tidak tersedia'
        }
      }
    }
    setTimeout(refreshStatus, 5000)
  }
  refreshStatus()
  document.querySelector('.add').onclick = () => {
    document.querySelector('#register').scrollIntoView({block:'center'})
    document.querySelector('#surface input')?.focus()
  }
  return flush
}

// The browser only receives email, role and the assigned IPs. The server
// checks the current permissions again on every request.
function manageUsers(profile, hosts) {
  const get = id => document.getElementById(id)
  const dialog = get('users')
  const form = get('userForm')
  const {email, password, role} = form.elements
  const grants = get('grants')
  const notice = get('notice')
  let directory, editing = '', saving = false
  const tell = (message, error = false) => {
    notice.classList.toggle('error', error)
    notice.textContent = message
  }
  function showAccess() {
    const staff = role.value === 'staff'
    grants.hidden = !staff
    get('accessHint').textContent = !staff
      ? 'Admin dapat mengelola pengguna dan mengakses semua host.'
      : hosts.length ? 'Pilih host untuk staff. Tanpa pilihan, tidak ada host yang bisa diakses.'
        : 'Belum ada host. Daftarkan host sebelum memberikan akses.'
  }
  function select(address) {
    if (saving) return
    editing = address
    const account = address ? directory.accounts[address] : null
    const locked = address === profile.email || address === directory.primary
    email.value = address
    email.readOnly = !!account
    password.value = ''
    password.required = !account
    password.disabled = locked
    get('passLabel').hidden = locked
    password.placeholder = account ? 'Kosongkan jika tidak diubah' : ''
    role.value = account?.role || 'staff'
    role.disabled = locked
    form.querySelector('h3').textContent = locked ? 'Detail pengguna' : account ? 'Ubah pengguna' : 'Tambah pengguna'
    get('saveUser').textContent = account ? 'Simpan perubahan' : 'Daftarkan pengguna'
    get('saveUser').hidden = locked
    get('deleteUser').hidden = !account || locked
    get('newUser').setAttribute('aria-current', String(!account))
    for (const item of get('accounts').children) item.setAttribute('aria-current', String(item.dataset.email === address))
    grants.replaceChildren()
    for (const [ip, name] of hosts) {
      const label = document.createElement('label')
      const box = document.createElement('input')
      box.type = 'checkbox'
      box.value = ip
      box.checked = account?.hosts.includes(ip) ?? false
      box.disabled = locked
      label.append(box, name + ' · ' + ip)
      grants.append(label)
    }
    showAccess()
    tell(locked ? 'Akun sendiri dan admin pertama tidak dapat diubah di sini.' : '')
  }
  async function reload() {
    const response = await fetch('/users.json')
    if (!response.ok) { location.replace('/'); return }
    directory = await response.json()
    const list = get('accounts')
    list.replaceChildren()
    for (const [address, info] of Object.entries(directory.accounts)) {
      const item = document.createElement('button')
      const note = document.createElement('small')
      item.dataset.email = address
      note.textContent = address === directory.primary ? 'Admin utama' : info.role === 'admin' ? 'Admin' : 'Staff · ' + info.hosts.length + ' host'
      if (address === profile.email) note.textContent += ' · Anda'
      item.append(address, note)
      item.onclick = () => select(address)
      list.append(item)
    }
  }
  async function save(action) {
    if (saving) return
    saving = true
    const address = email.value.trim().toLowerCase()
    const ips = [...grants.querySelectorAll(':checked')].map(box => box.value)
    const body = new URLSearchParams({action, email:address, role:role.value,
      password:action === 'delete' ? '' : password.value, hosts:ips.join(',')})
    tell('Menyimpan…')
    try {
      const result = await fetch('/users', {method:'POST', body})
      if (result.status === 401 || result.status === 403) { location.replace('/'); return }
      if (!result.ok) { tell(await result.text(), true); return }
      password.value = ''
      await reload()
      saving = false
      select(action === 'delete' ? '' : address)
      tell(action === 'delete' ? 'Pengguna dihapus.' : 'Hak akses tersimpan.')
    } catch { tell('Periksa koneksi dan muat ulang daftar pengguna.', true) }
    finally { saving = false }
  }
  get('people').onclick = async () => {
    try {
      await reload()
      if (!directory) return
      select('')
      dialog.showModal()
      email.focus()
    } catch { alert('Daftar pengguna tidak dapat dimuat.') }
  }
  get('closeUsers').onclick = () => dialog.close()
  dialog.onclose = () => { password.value = '' }
  role.onchange = showAccess
  get('newUser').onclick = () => select('')
  form.onsubmit = event => { event.preventDefault(); save(editing ? 'update' : 'create') }
  get('deleteUser').onclick = () => {
    if (editing && confirm('Hapus pengguna ' + editing + '?')) save('delete')
  }
}
