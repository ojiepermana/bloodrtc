// ui.web supplies the window and its allocator. Blood owns the form and actions.
export async function bindGateway(wasm, handle, alloc) {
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
  return () => {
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
}
