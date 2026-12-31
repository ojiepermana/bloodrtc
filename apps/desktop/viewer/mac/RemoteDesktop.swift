import SwiftUI
import WebKit

@main
struct RemoteDesktop: App {
    var body: some Scene {
        Window("Remote Desktop", id: "desktop") {
            Workspace()
                .frame(minWidth: 900, minHeight: 600)
                .preferredColorScheme(.light)
        }
        .defaultSize(width: 1280, height: 800)
    }
}

private struct Screen: NSViewRepresentable {
    let session: Session
    func makeNSView(context: Context) -> WKWebView { session.web }
    func updateNSView(_ view: WKWebView, context: Context) {}
}

// Select the property wrapper explicitly on Command Line Tools without SwiftUI macros.
private typealias ViewState<Value> = SwiftUI.State<Value>

private struct Workspace: View {
    @ViewState private var sessions: [Session] = []
    @ViewState private var selected: Session?
    @ViewState private var compact = false
    @ViewState private var address = ""
    @ViewState private var error = ""

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(spacing: 0) {
                ZStack {
                    ForEach(sessions) { session in
                        Screen(session: session)
                            .opacity(session === selected ? 1 : 0)
                            .allowsHitTesting(session === selected)
                            .accessibilityHidden(session !== selected)
                    }
                    if selected == nil { home }
                }
                Divider()
                HStack {
                    Text(selected?.ip ?? "Remote Desktop")
                    Spacer()
                    Text(selected?.network ?? "LAN dan Tailscale")
                    Divider().frame(height: 12)
                    Text("BloodRTC")
                }
                .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 14)
                .frame(height: 30).background(Color.gray.opacity(0.06))
            }
        }
        .onChange(of: selected) { previous, current in
            previous?.web.evaluateJavaScript("document.body.inert = true; release(); document.activeElement?.blur()")
            current?.web.evaluateJavaScript("document.body.inert = false")
        }
        .onDisappear { sessions.forEach { $0.close() }; sessions = []; selected = nil }
    }

    private var sidebar: some View {
        VStack(spacing: 8) {
            HStack {
                if !compact {
                    Text("Koneksi").font(.headline)
                    Spacer()
                }
                Button { compact.toggle() } label: { Image(systemName: "sidebar.left") }
                    .help(compact ? "Perluas panel" : "Ciutkan panel")
            }.padding(10)
            row("Koneksi Cepat", icon: "plus.circle", current: selected == nil) { selected = nil }
            if !compact, let identity = ViewerIdentity.current {
                Text("Kode Viewer").font(.caption).foregroundStyle(.secondary)
                Text(identity.code).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
            }
            Divider()
            ScrollView {
                ForEach(sessions) { session in
                    HStack(spacing: 2) {
                        row(session.ip, icon: "desktopcomputer", current: session === selected) {
                            selected = session
                        }
                        if !compact {
                            Button { remove(session) } label: { Image(systemName: "xmark").padding(5) }
                                .help("Tutup sesi")
                        }
                    }
                    .contextMenu { Button("Tutup sesi") { remove(session) } }
                }
            }
        }
        .buttonStyle(.plain).padding(10).frame(width: compact ? 72 : 220)
        .background(Color(red: 0.94, green: 0.96, blue: 0.98))
    }

    private func row(_ title: String, icon: String, current: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon).font(.system(size: 16)).foregroundStyle(.blue)
                if !compact { Text(title); Spacer() }
            }
            .padding(10).frame(maxWidth: .infinity)
            .background(current ? Color.blue.opacity(0.13) : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }.help(title)
    }

    private var home: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "desktopcomputer").font(.system(size: 36)).foregroundStyle(.blue)
            Text("Koneksi Cepat").font(.title2.bold())
            Text("Aktifkan Remote di BloodRTC Host, lalu masukkan alamat IP LAN atau Tailscale Mac tujuan.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Group {
                    if address.hasPrefix("http://") {
                        SecureField("Tautan sekali pakai", text: $address)
                    } else {
                        TextField("IP Host, misalnya 192.168.1.10 atau 100.64.0.5", text: $address)
                    }
                }
                .onSubmit(connect)
                Button("Hubungkan", action: connect).buttonStyle(.borderedProminent).disabled(address.isEmpty)
            }.controlSize(.large)
            if !error.isEmpty { Text(error).foregroundStyle(.red) }
            Label("Untuk akses otomatis, cocokkan kode Viewer di Host dan pilih Virtual Retina saat pertama terhubung lewat IP.", systemImage: "lock")
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(width: 460).frame(maxWidth: .infinity, maxHeight: .infinity).background(.white)
    }

    private func connect() {
        guard let link = HostLink(address) else {
            error = "Masukkan IPv4 LAN, IPv4 Tailscale, atau tautan lengkap dari Host."
            return
        }
        guard let url = Bundle.main.url(forResource: "viewer", withExtension: "html"),
              let page = try? String(contentsOf: url, encoding: .utf8) else {
            error = "Berkas viewer.html tidak ditemukan. Bangun ulang aplikasi."
            return
        }
        address = ""
        error = ""
        if let prior = sessions.first(where: { $0.ip == link.ip }) { remove(prior) }
        let session = Session(link, page: page)
        sessions.append(session)
        selected = session
    }

    private func remove(_ session: Session) {
        session.close()
        sessions.removeAll { $0 === session }
        if selected === session { selected = sessions.last }
    }
}
