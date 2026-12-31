import WebKit

struct HostLink {
    let ip: String
    let network: String
    let token: String?

    init?(_ text: String) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let ip: String
        if value.hasPrefix("http://") {
            guard let url = URL(string: value), let host = url.host,
                  let ticket = url.fragment, UUID(uuidString: ticket) != nil,
                  value == "http://\(host):7445/#\(ticket)" else { return nil }
            ip = host
            token = ticket
        } else {
            ip = value.hasSuffix(":7445") ? String(value.dropLast(5)) : value
            token = nil
        }
        let bytes = ip.components(separatedBy: ".").compactMap { UInt8($0) }
        guard bytes.count == 4, bytes.map(String.init).joined(separator: ".") == ip else { return nil }
        switch (bytes[0], bytes[1]) {
        case (10, _), (172, 16...31), (192, 168): network = "LAN"
        case (100, 64...127): network = "Tailscale"
        default: return nil
        }
        self.ip = ip
    }
}

// Only the bundled page may exchange one SDP offer. The token stays in Swift.
@MainActor
final class Signaling: NSObject, WKScriptMessageHandlerWithReply, URLSessionTaskDelegate {
    private var cancelled = false
    private var link: HostLink?
    private var route: TailRoute?
    private var task: URLSessionDataTask?

    init(_ link: HostLink) { self.link = link }

    func cancel() {
        guard !cancelled else { return }
        cancelled = true
        link = nil
        task?.cancel()
        // Give the ordered channel time to flush the disconnect message.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self.route = nil }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        if message.body is NSNull {
            cancel()
            replyHandler(true, nil)
            return
        }
        guard let link, message.frameInfo.isMainFrame,
              let sdp = message.body as? String, sdp.hasPrefix("v=0\r\n"), sdp.utf8.count <= 65536
        else { replyHandler(nil, "Invalid offer"); return }
        self.link = nil
        let origin = "http://\(link.ip):7445"
        let path = link.token == nil ? "/viewer" : "/offer"
        var request = URLRequest(url: URL(string: origin + path)!, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue(origin, forHTTPHeaderField: "Origin")
        if let token = link.token {
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        } else {
            request.setValue("1", forHTTPHeaderField: "X-BloodRTC-Viewer")
        }
        request.setValue("application/sdp", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(sdp.utf8)
        let session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: .main)
        if link.token == nil, let identity = ViewerIdentity.current {
            var probe = URLRequest(url: URL(string: origin + "/viewer/challenge")!, timeoutInterval: 4)
            probe.setValue("1", forHTTPHeaderField: "X-BloodRTC-Viewer")
            let unsigned = request
            task = session.dataTask(with: probe) { data, response, _ in
                MainActor.assumeIsolated {
                    guard !self.cancelled else {
                        session.invalidateAndCancel()
                        replyHandler(nil, "Cancelled")
                        return
                    }
                    var signed = unsigned
                    if (response as? HTTPURLResponse)?.statusCode == 200, let data, data.count == 36,
                       let nonce = String(data: data, encoding: .ascii) {
                        identity.sign(&signed, origin: origin, challenge: nonce)
                    }
                    self.submit(signed, link, session, replyHandler)
                }
            }
            task?.resume()
        } else {
            submit(request, link, session, replyHandler)
        }
    }

    private func submit(_ request: URLRequest, _ link: HostLink, _ session: URLSession,
                        _ replyHandler: @escaping (Any?, String?) -> Void) {
        task = session.dataTask(with: request) { data, response, error in
            guard error == nil, (response as? HTTPURLResponse)?.statusCode == 200,
                  let data, data.count <= 65536, let answer = String(data: data, encoding: .utf8),
                  answer.hasPrefix("v=0\r\n") else {
                replyHandler(nil, "Unavailable")
                return
            }
            MainActor.assumeIsolated {
                guard !self.cancelled else { replyHandler(nil, "Cancelled"); return }
                if link.network == "Tailscale" {
                    guard let route = TailRoute(answer: answer, host: link.ip) else {
                        replyHandler(nil, "Route unavailable")
                        return
                    }
                    self.route = route
                    replyHandler(route.answer, nil)
                } else {
                    replyHandler(answer, nil)
                }
            }
        }
        task?.resume()
        session.finishTasksAndInvalidate()
    }
}

@MainActor
final class Session: NSObject, Identifiable, WKNavigationDelegate {
    let ip: String
    let network: String
    let web: WKWebView
    private let signaling: Signaling

    init(_ link: HostLink, page: String) {
        ip = link.ip
        network = link.network
        signaling = Signaling(link)
        let config = WKWebViewConfiguration()
        config.preferences.isElementFullscreenEnabled = true
        config.websiteDataStore = .nonPersistent()
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.addScriptMessageHandler(signaling, contentWorld: .page, name: "bloodOffer")
        web = WKWebView(frame: .zero, configuration: config)
        super.init()
        web.navigationDelegate = self
        // WebKit exposes WebRTC in a trustworthy context. No local server is used.
        web.loadHTMLString(page, baseURL: URL(string: "http://localhost"))
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.request.url?.absoluteString == "http://localhost/" ? .allow : .cancel)
    }

    func close() {
        signaling.cancel()
        web.evaluateJavaScript("finish('Session ended')")
    }
}
