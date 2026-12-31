import Foundation

// 对应 entry/src/main/ets/network/ApiService.ets

struct ApiResult<T: Codable> {
    let code: Int
    let message: String
    let data: T?
}

final class ApiService {
    static let shared = ApiService()

    let domainManager = DomainManager()
    private var currentSession: UserSession?
    private var reloginTask: Task<UserSession?, Error>?

    private init() {}

    var session: UserSession? { return currentSession }

    func restoreSession(_ session: UserSession) {
        currentSession = session
        if !session.sessionToken.isEmpty {
            HttpClient.shared.setCookie(name: "AVS", value: session.sessionToken)
        }
    }

    static func buildFormBody(_ params: [String: String]) -> String {
        return params.map { key, value in
            let ek = key.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? key
            let ev = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
            return "\(ek)=\(ev)"
        }.joined(separator: "&")
    }

    func getImageBaseUrl() -> String {
        return PROT + domainManager.getBestImageDomain()
    }

    func getImageUrl(imgName: String, photoId: String) -> String {
        let name = imgName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.hasPrefix("https://") || name.hasPrefix("http://") { return name }
        let base = getImageBaseUrl()
        if name.hasPrefix("/") { return base + name }
        if name.isEmpty { return "" }
        return "\(base)/media/photos/\(photoId)/\(name)"
    }

    /// 服务器部分列表的 image 字段是 /media/... 绝对路径，部分则是文件名。
    func directImageURL(imgName: String, photoId: String) -> String? {
        let url = getImageUrl(imgName: imgName, photoId: photoId)
        return url.isEmpty ? nil : url
    }

    private var coverCache: [Int: String] = [:]
    private let coverLock = NSLock()

    func cachedCover(albumId: Int) -> String? {
        coverLock.lock(); defer { coverLock.unlock() }
        return coverCache[albumId]
    }

    private func cacheCover(_ url: String?, albumId: Int) {
        coverLock.lock(); defer { coverLock.unlock() }
        if let url = url, !url.isEmpty { coverCache[albumId] = url } else { coverCache.removeValue(forKey: albumId) }
    }

    /// 列表没有封面时，取详情中的第一章第一张图片作为封面。
    func resolveCover(albumId: Int, image: String, firstPhotoId: String? = nil) async -> String? {
        if let cached = cachedCover(albumId: albumId) { return cached }
        if let direct = directImageURL(imgName: image, photoId: firstPhotoId ?? String(albumId)) {
            cacheCover(direct, albumId: albumId)
            return direct
        }
        do {
            var photoId = firstPhotoId
            if photoId == nil || photoId?.isEmpty == true {
                let detailResult = try await getAlbumDetail(albumId: albumId)
                photoId = detailResult.data?.series.first?.id
            }
            guard let photoId = photoId, !photoId.isEmpty else { return nil }
            let ts = CryptoUtils.timestamp()
            let query = Self.buildFormBody(["comicName": "", "skip": "", "id": photoId])
            let resp = try await requestApi(
                path: "\(API_CHAPTER)/?\(query)", method: "GET", headers: buildTokenHeaders(ts: ts)
            )
            let chapter: ApiResult<[String: AnyCodable]> = try await decryptResponse(resp, ts: ts)
            guard let filename = chapter.data?["images"]?.arrayValue.first, !filename.isEmpty else { return nil }
            let url = "\(getImageBaseUrl())/media/photos/\(photoId)/\(filename)"
            cacheCover(url, albumId: albumId)
            return url
        } catch {
            return nil
        }
    }

    /// 图片下载失败时轮换 CDN 域名，避免单个节点 403/404 导致永久空白。
    func imageURLCandidates(_ rawURL: String) -> [String] {
        guard let components = URLComponents(string: rawURL), let host = components.host else { return [rawURL] }
        guard DOMAIN_IMAGE_LIST.contains(host) else { return [rawURL] }
        return DOMAIN_IMAGE_LIST.map { domain in
            var c = components
            c.scheme = "https"
            c.host = domain
            return c.string ?? rawURL
        }
    }

    private func buildTokenHeaders(ts: String, secret: String = APP_TOKEN_SECRET) -> [String: String] {
        let result = CryptoUtils.tokenAndTokenparam(ts: ts, secret: secret)
        return ["token": result.token, "tokenparam": result.tokenparam, "version": APP_VERSION]
    }

    private func requestApi(
        path: String,
        method: String,
        body: String? = nil,
        headers: [String: String] = [:]
    ) async throws -> String {
        var lastError: Error?
        var tried: Set<String> = []
        for _ in 0..<DOMAIN_API_LIST.count {
            let domain = domainManager.getBestApiDomain()
            if tried.contains(domain) { continue }
            tried.insert(domain)
            let url = PROT + domain + path
            do {
                let result = method == "POST"
                    ? try await HttpClient.shared.post(url: url, body: body ?? "", headers: headers, retries: 1)
                    : try await HttpClient.shared.get(url: url, headers: headers, retries: 1)
                domainManager.reportApiSuccess(domain)
                return result
            } catch {
                lastError = error
                domainManager.reportApiFailure(domain)
                let msg = error.localizedDescription
                if msg.contains("HTTP 401") {
                    if path == API_LOGIN {
                        throw NSError(domain: "ApiService", code: 401, userInfo: [NSLocalizedDescriptionKey: "账号或密码错误，请检查后重试"])
                    }
                    throw NSError(domain: "ApiService", code: 401, userInfo: [NSLocalizedDescriptionKey: "AUTH_EXPIRED: HTTP 401"])
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
        throw lastError ?? NSError(domain: "ApiService", code: -1, userInfo: [NSLocalizedDescriptionKey: "所有 API 域名请求均失败: \(path)"])
    }

    private func decryptResponse<T: Codable>(_ respStr: String, ts: String) async throws -> ApiResult<T> {
        let cleaned = HttpClient.sanitizeResponseText(respStr)
        guard let outerObj = try? JSONSerialization.jsonObject(with: Data(cleaned.utf8)) as? [String: Any] else {
            let plain = try CryptoUtils.decodeRespData(data: cleaned, ts: ts)
            let value = try JSONDecoder().decode(T.self, from: Data(plain.utf8))
            return ApiResult(code: 200, message: "", data: value)
        }
        let code = (outerObj["code"] as? Int) ?? 0
        let message = (outerObj["message"] as? String) ?? ""
        guard code == 200 else {
            return ApiResult(code: code, message: message, data: nil)
        }
        guard let raw = outerObj["data"] else {
            return ApiResult(code: code, message: message, data: nil)
        }
        if let enc = raw as? String, !enc.isEmpty {
            let plain = try CryptoUtils.decodeRespData(data: enc, ts: ts)
            let value = try JSONDecoder().decode(T.self, from: Data(plain.utf8))
            return ApiResult(code: code, message: message, data: value)
        }
        let json = try JSONSerialization.data(withJSONObject: raw)
        let value = try JSONDecoder().decode(T.self, from: json)
        return ApiResult(code: code, message: message, data: value)
    }

    /// 首页推荐分区
    func getPromote(page: Int = 0) async throws -> ApiResult<[JmPromoteSection]> {
        let ts = CryptoUtils.timestamp()
        let resp = try await requestApi(path: "/promote?page=\(page)", method: "GET", headers: buildTokenHeaders(ts: ts))
        return try await decryptResponse(resp, ts: ts)
    }

    /// 最新上传
    func getLatest(page: Int = 0) async throws -> ApiResult<[RespJmAlbumInfo]> {
        let ts = CryptoUtils.timestamp()
        let resp = try await requestApi(path: "/latest?page=\(page)", method: "GET", headers: buildTokenHeaders(ts: ts))
        return try await decryptResponse(resp, ts: ts)
    }

    /// 分类列表
    func getCategoryList(category: String = "0", order: String = "mr", page: Int = 1) async throws -> ApiResult<SearchResultData> {
        let ts = CryptoUtils.timestamp()
        let params: [String: String] = ["page": String(page), "order": "", "o": order, "c": category]
        let query = Self.buildFormBody(params)
        let resp = try await requestApi(path: "\(API_CATEGORIES_FILTER)?\(query)", method: "GET", headers: buildTokenHeaders(ts: ts))
        return try await decryptResponse(resp, ts: ts)
    }

    /// 搜索
    func search(keyword: String, page: Int = 1, order: String = "mr", time: String = "a") async throws -> ApiResult<SearchResultData> {
        let ts = CryptoUtils.timestamp()
        let params: [String: String] = [
            "main_tag": "0", "search_query": keyword, "page": String(page),
            "o": order.isEmpty ? "mr" : order, "t": time.isEmpty ? "a" : time
        ]
        let resp = try await requestApi(path: "\(API_SEARCH)?\(Self.buildFormBody(params))", method: "GET", headers: buildTokenHeaders(ts: ts))
        return try await decryptResponse(resp, ts: ts)
    }

    /// 专辑详情
    func getAlbumDetail(albumId: Int) async throws -> ApiResult<JmAlbumDetail> {
        let ts = CryptoUtils.timestamp()
        let resp = try await requestApi(path: "\(API_ALBUM)?id=\(albumId)", method: "GET", headers: buildTokenHeaders(ts: ts))
        return try await decryptResponse(resp, ts: ts)
    }

    /// 章节图片列表（/chapter + /chapter_view_template 提取 scramble_id）
    func getChapterPictures(photoId: String, scrambleId: Int = SCRAMBLE_220980) async throws -> PictureData {
        let ts1 = CryptoUtils.timestamp()
        let chapterQuery = Self.buildFormBody(["comicName": "", "skip": "", "id": photoId])
        let chapterResp = try await requestApi(
            path: "\(API_CHAPTER)/?\(chapterQuery)", method: "GET", headers: buildTokenHeaders(ts: ts1)
        )
        let apiResp: ApiResult<[String: AnyCodable]> = try await decryptResponse(chapterResp, ts: ts1)
        guard apiResp.code == 200, let raw = apiResp.data else {
            throw NSError(domain: "ApiService", code: -3, userInfo: [NSLocalizedDescriptionKey: "获取章节失败: \(apiResp.message)"])
        }
        let rawImages = raw["images"]?.arrayValue ?? []
        let photoName = raw["name"]?.stringValue ?? ""

        var fetchedScramble = scrambleId
        let ts2 = CryptoUtils.timestamp()
        let scrambleQuery = Self.buildFormBody([
            "id": photoId, "mode": "vertical", "page": "0", "app_img_shunt": "NaN"
        ])
        if let html = try? await requestApi(
            path: "\(API_SCRAMBLE)?\(scrambleQuery)", method: "GET",
            headers: buildTokenHeaders(ts: ts2, secret: APP_TOKEN_SECRET_2)
        ) {
            if let range = html.range(of: "var scramble_id = (\\d+);", options: .regularExpression) {
                let matched = html[range]
                let digits = matched.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
                if let value = Int(digits) { fetchedScramble = value }
            }
        }

        let base = getImageBaseUrl()
        let images = rawImages.map { filename -> JmImageInfo in
            let url = "\(base)/media/photos/\(photoId)/\(filename)"
            return JmImageInfo(imgName: filename, imgUrl: url, downloadUrl: url)
        }
        return PictureData(pictures: JmPictureResp(
            id: Int(photoId) ?? 0, photoId: photoId, name: photoName,
            images: images, scrambleId: fetchedScramble
        ))
    }

    /// 登录
    func login(username: String, password: String) async throws -> UserSession {
        let ts = CryptoUtils.timestamp()
        let body = Self.buildFormBody(["username": username, "password": password])
        let resp = try await requestApi(path: API_LOGIN, method: "POST", body: body, headers: buildTokenHeaders(ts: ts))
        let result: ApiResult<JmUserData> = try await decryptResponse(resp, ts: ts)
        guard result.code == 200, let user = result.data else {
            throw NSError(domain: "ApiService", code: -4, userInfo: [NSLocalizedDescriptionKey: result.message.isEmpty ? "登录失败" : result.message])
        }
        let session = UserSession.fromApiData(user)
        currentSession = session
        if !session.sessionToken.isEmpty { HttpClient.shared.setCookie(name: "AVS", value: session.sessionToken) }
        return session
    }

    func logout() {
        currentSession = nil
        HttpClient.shared.clearAllCookies()
    }

    /// 收藏列表
    func getFavorites(page: Int = 1, folderId: String = "0", order: String = "mr") async throws -> ApiResult<FavoritePageData> {
        let ts = CryptoUtils.timestamp()
        let body = Self.buildFormBody(["page": String(page), "folder_id": folderId, "o": order])
        let resp = try await requestApi(path: API_FAVORITE, method: "POST", body: body, headers: buildTokenHeaders(ts: ts))
        return try await decryptResponse(resp, ts: ts)
    }

    /// 收藏 / 取消收藏
    func toggleFavorite(albumId: String) async throws -> Bool {
        let ts = CryptoUtils.timestamp()
        let body = Self.buildFormBody(["aid": albumId])
        let resp = try await requestApi(path: API_FAVORITE, method: "POST", body: body, headers: buildTokenHeaders(ts: ts))
        let result: ApiResult<[String: AnyCodable]> = try await decryptResponse(resp, ts: ts)
        return (result.data?["status"]?.stringValue ?? "") == "1"
    }

    /// 浏览历史
    func getWatchList(page: Int = 1) async throws -> ApiResult<WatchListData> {
        let ts = CryptoUtils.timestamp()
        let resp = try await requestApi(path: "\(API_WATCH_LIST)?page=\(page)", method: "GET", headers: buildTokenHeaders(ts: ts))
        return try await decryptResponse(resp, ts: ts)
    }

    /// 删除单条观看记录
    func deleteWatchRecord(albumId: String) async throws {
        let ts = CryptoUtils.timestamp()
        let body = Self.buildFormBody(["id": albumId])
        let resp = try await requestApi(path: API_WATCH_LIST, method: "POST", body: body, headers: buildTokenHeaders(ts: ts))
        let result: ApiResult<WatchListData> = try await decryptResponse(resp, ts: ts)
        guard result.code == 200 else {
            throw NSError(domain: "ApiService", code: result.code, userInfo: [NSLocalizedDescriptionKey: result.message.isEmpty ? "删除观看记录失败" : result.message])
        }
    }

    /// 管理收藏夹（add/edit/move/del）
    func manageFavoriteFolder(
        type: String,
        folderId: String = "",
        folderName: String = "",
        albumId: String = ""
    ) async throws -> FavoriteActionResult {
        var params: [String: String] = ["type": type]
        if !folderId.isEmpty { params["folder_id"] = folderId }
        if !folderName.isEmpty { params["folder_name"] = folderName }
        if !albumId.isEmpty { params["aid"] = albumId }
        let ts = CryptoUtils.timestamp()
        let body = Self.buildFormBody(params)
        let resp = try await requestApi(path: API_FAVORITE_FOLDER, method: "POST", body: body, headers: buildTokenHeaders(ts: ts))
        let result: ApiResult<FavoriteActionResult> = try await decryptResponse(resp, ts: ts)
        guard result.code == 200, let data = result.data else {
            throw NSError(domain: "ApiService", code: result.code, userInfo: [NSLocalizedDescriptionKey: result.message.isEmpty ? "收藏夹操作失败" : result.message])
        }
        return data
    }

    /// 将收藏作品移动到指定收藏夹
    @discardableResult
    func moveFavoriteToFolder(albumId: String, folderId: String) async throws -> FavoriteActionResult {
        return try await manageFavoriteFolder(type: "move", folderId: folderId, albumId: albumId)
    }

    /// 论坛 / 评论列表（原版契约：GET /forum?mode=manhua&aid=xxx&page=N）
    func getComments(mode: String = "manhua", albumId: String = "", page: Int = 1) async throws -> CommentPageData {
        var params: [String: String] = ["mode": mode, "page": String(page)]
        if !albumId.isEmpty { params["aid"] = albumId }
        let ts = CryptoUtils.timestamp()
        let resp = try await requestApi(path: "\(API_FORUM)?\(Self.buildFormBody(params))", method: "GET", headers: buildTokenHeaders(ts: ts))
        let result: ApiResult<CommentPageData> = try await decryptResponse(resp, ts: ts)
        guard result.code == 200, let data = result.data else {
            throw NSError(domain: "ApiService", code: result.code, userInfo: [NSLocalizedDescriptionKey: result.message.isEmpty ? "获取评论失败" : result.message])
        }
        return data
    }

    /// 我的评论
    func getMyComments(page: Int = 1) async throws -> CommentPageData {
        return try await getComments(mode: "undefined", albumId: "", page: page)
    }

    /// 发送评论 / 回复
    func sendComment(albumId: String, comment: String, commentId: String = "") async throws -> String {
        var params: [String: String] = ["comment": comment, "aid": albumId]
        if !commentId.isEmpty { params["comment_id"] = commentId }
        let ts = CryptoUtils.timestamp()
        let body = Self.buildFormBody(params)
        let resp = try await requestApi(path: API_COMMENT, method: "POST", body: body, headers: buildTokenHeaders(ts: ts))
        let result: ApiResult<SendCommentData> = try await decryptResponse(resp, ts: ts)
        guard result.code == 200 else {
            throw NSError(domain: "ApiService", code: result.code, userInfo: [NSLocalizedDescriptionKey: result.message.isEmpty ? "发送评论失败" : result.message])
        }
        return result.data?.msg ?? "评论成功"
    }
}

/// 动态 JSON 值辅助（用于 /chapter 的 images 数组等不规则结构）
struct AnyCodable: Codable {
    let value: Any

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let s = try? container.decode(String.self) { value = s }
        else if let i = try? container.decode(Int.self) { value = i }
        else if let d = try? container.decode(Double.self) { value = d }
        else if let b = try? container.decode(Bool.self) { value = b }
        else if let arr = try? container.decode([AnyCodable].self) { value = arr }
        else if let dict = try? container.decode([String: AnyCodable].self) { value = dict }
        else { value = NSNull() }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if let s = value as? String { try container.encode(s) }
        else if let i = value as? Int { try container.encode(i) }
        else if let d = value as? Double { try container.encode(d) }
        else if let b = value as? Bool { try container.encode(b) }
        else { try container.encodeNil() }
    }

    var stringValue: String? { return value as? String }
    var arrayValue: [String] {
        if let arr = value as? [AnyCodable] {
            return arr.compactMap { $0.stringValue }
        }
        return []
    }
}
