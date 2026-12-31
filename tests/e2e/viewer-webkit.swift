import WebKit
import CryptoKit

extension ViewerIdentity {
    static var testIdentity: ViewerIdentity? {
        let url = URL(fileURLWithPath: CommandLine.arguments[2])
        if CommandLine.arguments[1] == "other" { return ViewerIdentity(key: .init()) }
        if let bytes = try? Data(contentsOf: url) {
            return try? ViewerIdentity(key: P256.Signing.PrivateKey(rawRepresentation: bytes))
        }
        let key = P256.Signing.PrivateKey()
        try! key.rawRepresentation.write(to: url, options: .atomic)
        return ViewerIdentity(key: key)
    }
}

// Run against the synthetic Host only. Exercise the same page and signaling as the app.
@main @MainActor
struct ViewerProbe {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let scenario = CommandLine.arguments[1]
        let mode = ["pair":"silent", "resume":"silent", "other":"deny", "revoked":"deny"][scenario] ?? scenario
        let link = HostLink(readLine()!)!
        let token = UUID().uuidString
        precondition(HostLink(" 192.168.1.20:7445 ")?.ip == "192.168.1.20")
        precondition(HostLink("100.127.255.254")?.network == "Tailscale")
        precondition(HostLink("10.0.0.1:9999") == nil)
        precondition(HostLink("http://10.0.0.1:7445/#\(token)")?.token == token)
        for ip in ["127.0.0.1", "100.128.0.1", "172.32.0.1", "10.0.0.1@example.org"] {
            precondition(HostLink(ip) == nil)
            precondition(HostLink("http://\(ip):7445/#\(token)") == nil)
        }
        precondition(HostLink("http://10.0.0.1:7445/#invalid") == nil)
        let session = Session(link, page: try String(contentsOfFile: "apps/desktop/host/native/viewer.html", encoding: .utf8))
        let window = NSWindow(contentRect: NSMakeRect(0,0,900,600), styleMask: .titled, backing: .buffered, defer: false)
        defer { withExtendedLifetime(window) {} }
        window.contentView = session.web
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(session.web)
        app.activate(ignoringOtherApps: true)
        Task {
            do {
                while session.web.isLoading { try await Task.sleep(for: .milliseconds(50)) }
                let result = try await session.web.callAsyncJavaScript("""
                const sleep = ms => new Promise(resolve => setTimeout(resolve,ms))
                while (typeof window.finish !== 'function') await sleep(50)
                if (scenario === 'deny') {
                  while (!ended) await sleep(50)
                  return !pc || pc.connectionState === 'closed'
                }
                while (!ended && (video.readyState < 2 || video.videoWidth < 600 || settings.hidden)) await sleep(50)
                if (ended || mode !== Number(scenario === 'control' || scenario.endsWith('Control'))) return false
                settings.click()
                const values = () => controls.map(c => c.type === 'radio' ? c.checked : valueOfControl(c)).join()
                if (scenario === 'control') {
                  if (!hasSound || values() !== '75,30,20,true,false') return false
                  for (const [i,value] of [[0,37],[1,60],[2,2],[4,1]]) {
                    const c = controls[i]
                    if (c.disabled) return false
                    if (i === 4) c.click()
                    else { c.value = value; c.onchange() }
                    const waiting = saved.textContent
                    while (!ended && saved.textContent === waiting) await sleep(20)
                  }
                } else if (scenario.endsWith('Control')) {
                  if (controls[1].disabled || controls[2].disabled) return false
                  await sleep(1200)
                } else if (!controls[1].disabled || !controls[2].disabled || !controls[4].disabled) return false
                if (scenario === 'silent' || scenario.endsWith('Control')) {
                  if (hasSound || !controls[0].disabled || values() !== '75,30,20,true,false') return false
                } else {
                  if (!hasSound || values() !== '37,60,20,false,true') return false
                  while (!ended && sound.currentTime <= 0) await sleep(50)
                }
                showSettings(false)
                while (!ended && document.activeElement !== video) {
                  video.focus()
                  await sleep(50)
                }
                if (ended) return false
                video.onkeydown({code:'KeyB',type:'keydown',preventDefault(){}})
                video.onwheel({clientX:450,clientY:300,buttons:0,deltaMode:0,deltaX:0,deltaY:20,preventDefault(){}})
                release()
                await sleep(300)
                stopButton.click()
                return true
                """, arguments: ["scenario":mode], in: nil, contentWorld: .page)
                guard result as? Bool == true else { exit(1) }
                try await Task.sleep(for: .milliseconds(250))
                exit(0)
            } catch { print(error); exit(1) }
        }
        app.run()
    }
}
