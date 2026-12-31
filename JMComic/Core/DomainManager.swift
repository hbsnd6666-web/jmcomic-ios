import Foundation

// 对应 entry/src/main/ets/network/DomainManager.ets（域名故障转移：失败计数 + 并行探活）

final class DomainManager {
    private let lock = NSLock()
    private var apiFailures: [String: Int] = [:]
    private var imageFailures: [String: Int] = [:]
    private var lastProbe: Date = Date()

    func getBestApiDomain() -> String {
        return pickBest(domains: DOMAIN_API_LIST, failures: &apiFailures)
    }

    func getBestImageDomain() -> String {
        return pickBest(domains: DOMAIN_IMAGE_LIST, failures: &imageFailures)
    }

    func reportApiSuccess(_ domain: String) {
        lock.lock(); apiFailures[domain] = 0; lock.unlock()
    }

    func reportApiFailure(_ domain: String) {
        lock.lock(); apiFailures[domain, default: 0] += 1; lock.unlock()
        maybeReprobe()
    }

    func reportImageSuccess(_ domain: String) {
        lock.lock(); imageFailures[domain] = 0; lock.unlock()
    }

    func reportImageFailure(_ domain: String) {
        lock.lock(); imageFailures[domain, default: 0] += 1; lock.unlock()
        maybeReprobe()
    }

    private func pickBest(domains: [String], failures: inout [String: Int]) -> String {
        lock.lock()
        let sorted = domains.sorted { (failures[$0] ?? 0) < (failures[$1] ?? 0) }
        let best = sorted.first ?? domains[0]
        lock.unlock()
        return best
    }

    private func maybeReprobe() {
        lock.lock()
        let shouldProbe = Date().timeIntervalSince(lastProbe) > 180
        if shouldProbe { lastProbe = Date() }
        lock.unlock()
        if shouldProbe {
            Task {
                for domain in DOMAIN_API_LIST {
                    _ = try? await HttpClient.shared.get(url: PROT + domain + "/", headers: [:], retries: 1)
                }
            }
        }
    }
}
