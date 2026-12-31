import Foundation

// 对应 entry/src/main/ets/network/HttpClient.ets

final class HttpClient {
    static let shared = HttpClient()

    private let lock = NSLock()
    private var globalCookies: [String: String] = [:]
    private static let importantCookies = ["AVS", "ipcountry", "ipm5", "__cflb"]

    private init() {}

    func setCookie(name: String, value: String) {
        lock.lock(); globalCookies[name] = value; lock.unlock()
    }

    func forceSetCookie(name: String, value: String) {
        setCookie(name: name, value: value)
    }

    func deleteCookie(name: String) {
        lock.lock(); globalCookies.removeValue(forKey: name); lock.unlock()
    }

    func clearAllCookies() {
        lock.lock(); globalCookies.removeAll(); lock.unlock()
    }

    func getCookiesString() -> String {
        lock.lock()
        let snapshot = globalCookies
        lock.unlock()
        var parts: [String] = []
        for key in Self.importantCookies {
            if let value = snapshot[key] { parts.append("\(key)=\(value)") }
        }
        for (key, value) in snapshot where !Self.importantCookies.contains(key) {
            parts.append("\(key)=\(value)")
        }
        return parts.joined(separator: "; ")
    }

    func parseAndSaveCookies(_ headers: [AnyHashable: Any]) {
        guard let raw = headers["Set-Cookie"] ?? headers["set-cookie"] else { return }
        let items: [String]
        if let arr = raw as? [String] { items = arr }
        else if let str = raw as? String { items = str.components(separatedBy: ", ") }
        else { return }

        for item in items {
            let firstPart = item.components(separatedBy: ";").first ?? item
            guard let eq = firstPart.firstIndex(of: "=") else { continue }
            let name = String(firstPart[..<eq]).trimmingCharacters(in: .whitespaces)
            let value = String(firstPart[firstPart.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            if name.isEmpty || value.isEmpty { continue }
            if name == "AVS" {
                lock.lock()
                let exists = globalCookies["AVS"] != nil
                lock.unlock()
                if exists { continue }
            }
            setCookie(name: name, value: value)
        }
    }

    static func sanitizeResponseText(_ text: String) -> String {
        var result = text
        while result.first == "\u{FEFF}" { result.removeFirst() }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func get(url: String, headers: [String: String] = [:], retries: Int = DEFAULT_RETRY_TIMES) async throws -> String {
        return try await requestWithRetry(url: url, method: "GET", body: nil, headers: headers, retries: retries)
    }

    func post(url: String, body: String = "", headers: [String: String] = [:], retries: Int = DEFAULT_RETRY_TIMES) async throws -> String {
        return try await requestWithRetry(url: url, method: "POST", body: body, headers: headers, retries: retries)
    }

    func downloadBinary(url: String, headers: [String: String] = [:]) async throws -> Data {
        var all = APP_HEADERS_IMAGE.merging(headers) { _, new in new }
        let cookies = getCookiesString()
        if !cookies.isEmpty { all["Cookie"] = cookies }
        guard let requestURL = URL(string: url) else {
            throw NSError(domain: "HttpClient", code: -2, userInfo: [NSLocalizedDescriptionKey: "Invalid URL: \(url)"])
        }
        var request = URLRequest(url: requestURL)
        request.httpMethod = "GET"
        request.allHTTPHeaderFields = all
        request.timeoutInterval = 60
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw NSError(domain: "HttpClient", code: code, userInfo: [NSLocalizedDescriptionKey: "HTTP \(code): \(url)"])
        }
        return data
    }

    private func requestWithRetry(
        url: String, method: String, body: String?, headers: [String: String], retries: Int
    ) async throws -> String {
        var lastError: Error?
        let count = max(1, retries)
        for i in 0..<count {
            do {
                return try await doRequest(url: url, method: method, body: body, extraHeaders: headers)
            } catch {
                lastError = error
                if i < count - 1 {
                    try? await Task.sleep(nanoseconds: UInt64(1000 * (i + 1)) * 1_000_000)
                }
            }
        }
        throw lastError ?? NSError(domain: "HttpClient", code: -1, userInfo: [NSLocalizedDescriptionKey: "Request failed"])
    }

    private func doRequest(
        url: String, method: String, body: String?, extraHeaders: [String: String]
    ) async throws -> String {
        guard let requestURL = URL(string: url) else {
            throw NSError(domain: "HttpClient", code: -2, userInfo: [NSLocalizedDescriptionKey: "Invalid URL: \(url)"])
        }
        var all = APP_HEADERS_TEMPLATE.merging(extraHeaders) { _, new in new }
        let cookies = getCookiesString()
        if !cookies.isEmpty { all["Cookie"] = cookies }
        if method == "POST" && body != nil && all["Content-Type"] == nil {
            all["Content-Type"] = "application/x-www-form-urlencoded"
        }
        var request = URLRequest(url: requestURL)
        request.httpMethod = method
        request.allHTTPHeaderFields = all
        request.timeoutInterval = 30
        if method == "POST", let body = body {
            request.httpBody = Data(body.utf8)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "HttpClient", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid response"])
        }
        if http.statusCode == 200 {
            parseAndSaveCookies(http.allHeaderFields)
            let text = String(data: data, encoding: .utf8) ?? ""
            return Self.sanitizeResponseText(text)
        }
        throw NSError(domain: "HttpClient", code: http.statusCode,
                      userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode): \(url)"])
    }
}
