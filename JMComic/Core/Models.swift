import Foundation

// API DTO + 应用模型，对应 models/dto/ApiDto.ets 与 models/Album.ets

struct CategoryBean: Codable, Equatable {
    let id: Int
    let title: String

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(Int.self, forKey: .id)) ?? 0
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
    }
}

struct JmAlbumSeries: Codable, Equatable, Hashable {
    let id: String
    let name: String
    let sort: Int

    enum CodingKeys: String, CodingKey { case id, name, sort }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let i = try? c.decode(Int.self, forKey: .id) { id = String(i) }
        else { id = (try? c.decode(String.self, forKey: .id)) ?? "" }
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        if let i = try? c.decode(Int.self, forKey: .sort) { sort = i }
        else { sort = Int((try? c.decode(String.self, forKey: .sort)) ?? "") ?? 0 }
    }
}

struct RespJmAlbumInfo: Codable, Identifiable, Equatable, Hashable {
    let id: Int
    let name: String
    let author: [String]
    let image: String
    let description: String
    let category: String
    let totalViews: String
    let totalPicture: String
    let likes: String
    let addtime: String
    let series: [JmAlbumSeries]

    enum CodingKeys: String, CodingKey {
        case id, name, author, image, description, category
        case totalViews = "total_views"
        case totalPicture = "total_picture"
        case likes, addtime, series
    }

    init(id: Int, name: String, author: [String], image: String, description: String, category: String,
         totalViews: String = "0", totalPicture: String = "0", likes: String = "0", addtime: String = "",
         series: [JmAlbumSeries] = []) {
        self.id = id
        self.name = name
        self.author = author
        self.image = image
        self.description = description
        self.category = category
        self.totalViews = totalViews
        self.totalPicture = totalPicture
        self.likes = likes
        self.addtime = addtime
        self.series = series
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let i = try? c.decode(Int.self, forKey: .id) { id = i }
        else { id = Int((try? c.decode(String.self, forKey: .id)) ?? "") ?? 0 }
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        if let arr = try? c.decode([String].self, forKey: .author) { author = arr }
        else if let s = try? c.decode(String.self, forKey: .author) { author = [s] }
        else { author = [] }
        image = (try? c.decode(String.self, forKey: .image)) ?? ""
        description = (try? c.decode(String.self, forKey: .description)) ?? ""
        if let s = try? c.decode(String.self, forKey: .category) { category = s }
        else if let obj = try? c.decode(CategoryBean.self, forKey: .category) { category = obj.title }
        else { category = "" }
        totalViews = (try? c.decode(String.self, forKey: .totalViews)) ?? "0"
        totalPicture = (try? c.decode(String.self, forKey: .totalPicture)) ?? "0"
        likes = (try? c.decode(String.self, forKey: .likes)) ?? "0"
        addtime = (try? c.decode(String.self, forKey: .addtime)) ?? ""
        series = (try? c.decode([JmAlbumSeries].self, forKey: .series)) ?? []
    }
}

struct JmPromoteSection: Codable {
    let title: String
    let content: [RespJmAlbumInfo]
}

struct JmAlbumDetail: Codable, Identifiable {
    let id: Int
    let name: String
    let author: [String]
    let description: String
    let addtime: String
    let category: CategoryBean?
    let totalViews: String
    let likes: String
    let series: [JmAlbumSeries]
    let commentTotal: Int
    let tags: [String]
    let image: String
    let isFavorite: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, author, description, addtime, category
        case totalViews = "total_views"
        case likes, series
        case commentTotal = "comment_total"
        case tags, image
        case isFavorite = "is_favorite"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(Int.self, forKey: .id)) ?? 0
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        if let arr = try? c.decode([String].self, forKey: .author) { author = arr }
        else if let s = try? c.decode(String.self, forKey: .author) { author = [s] }
        else { author = [] }
        description = (try? c.decode(String.self, forKey: .description)) ?? ""
        addtime = (try? c.decode(String.self, forKey: .addtime)) ?? ""
        category = try? c.decode(CategoryBean.self, forKey: .category)
        totalViews = (try? c.decode(String.self, forKey: .totalViews)) ?? "0"
        likes = (try? c.decode(String.self, forKey: .likes)) ?? "0"
        series = (try? c.decode([JmAlbumSeries].self, forKey: .series)) ?? []
        commentTotal = (try? c.decode(Int.self, forKey: .commentTotal)) ?? 0
        tags = (try? c.decode([String].self, forKey: .tags)) ?? []
        image = (try? c.decode(String.self, forKey: .image)) ?? ""
        isFavorite = (try? c.decode(Bool.self, forKey: .isFavorite)) ?? false
    }
}

struct JmImageInfo: Codable, Equatable {
    let imgName: String
    let imgUrl: String
    let downloadUrl: String

    enum CodingKeys: String, CodingKey {
        case imgName = "img_name"
        case imgUrl = "img_url"
        case downloadUrl = "download_url"
    }
}

struct JmPictureResp: Codable {
    let id: Int
    let photoId: String
    let name: String
    let images: [JmImageInfo]
    let scrambleId: Int

    enum CodingKeys: String, CodingKey {
        case id
        case photoId = "photo_id"
        case name, images
        case scrambleId = "scramble_id"
    }
}

struct PictureData: Codable {
    let pictures: JmPictureResp
}

struct SearchResultData: Codable {
    let content: [RespJmAlbumInfo]
    let total: String
}

struct FavoriteFolderItem: Codable, Identifiable {
    let fid: String
    let name: String
    var id: String { fid }
    enum CodingKeys: String, CodingKey { case fid = "FID", name }
}

struct FavoriteAlbumItem: Codable, Identifiable {
    let id: Int
    let name: String
    let author: [String]
    let description: String
    let image: String
    let category: String

    enum CodingKeys: String, CodingKey { case id, name, author, description, image, category }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = Int((try? c.decode(String.self, forKey: .id)) ?? "") ?? 0
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        if let arr = try? c.decode([String].self, forKey: .author) { author = arr }
        else if let s = try? c.decode(String.self, forKey: .author) { author = [s] }
        else { author = [] }
        description = (try? c.decode(String.self, forKey: .description)) ?? ""
        image = (try? c.decode(String.self, forKey: .image)) ?? ""
        if let s = try? c.decode(String.self, forKey: .category) { category = s }
        else if let obj = try? c.decode(CategoryBean.self, forKey: .category) { category = obj.title }
        else { category = "" }
    }
}

struct FavoritePageData: Codable {
    let list: [FavoriteAlbumItem]
    let folderList: [FavoriteFolderItem]
    let total: Int
    enum CodingKeys: String, CodingKey {
        case list
        case folderList = "folder_list"
        case total
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        list = (try? c.decode([FavoriteAlbumItem].self, forKey: .list)) ?? []
        folderList = (try? c.decode([FavoriteFolderItem].self, forKey: .folderList)) ?? []
        total = (try? c.decode(Int.self, forKey: .total)) ?? 0
    }
}

struct WatchListData: Codable {
    let content: [RespJmAlbumInfo]
    let total: Int
    enum CodingKeys: String, CodingKey { case content, total }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        content = (try? c.decode([RespJmAlbumInfo].self, forKey: .content)) ?? []
        total = (try? c.decode(Int.self, forKey: .total)) ?? 0
    }
}

struct FavoriteActionResult: Codable {
    let status: String?
    let msg: String?
    let folderList: [FavoriteFolderItem]?
    enum CodingKeys: String, CodingKey {
        case status, msg
        case folderList = "folder_list"
    }
}

struct SendCommentData: Codable {
    let msg: String?
    let commentId: String?
    enum CodingKeys: String, CodingKey {
        case msg
        case commentId = "comment_id"
    }
}

struct JmUserData: Codable {
    let uid: String
    let username: String
    let email: String
    let photo: String
    let coin: Int
    let level: Int
    let levelName: String
    let albumFavorites: Int
    let albumFavoritesMax: Int
    let sessionToken: String

    enum CodingKeys: String, CodingKey {
        case uid, username, email, photo, coin, level
        case levelName = "level_name"
        case albumFavorites = "album_favorites"
        case albumFavoritesMax = "album_favorites_max"
        case sessionToken = "s"
    }
}

struct CommentInfoRaw: Codable, Identifiable {
    let cid: String
    let uid: String
    let username: String
    let content: String
    let likes: Int
    let addtime: String
    let replys: [CommentInfoRaw]

    var id: String { cid }
    enum CodingKeys: String, CodingKey {
        case cid = "CID", uid = "UID", username, content, likes, addtime, replys
    }
}

struct CommentPageData: Codable {
    let list: [CommentInfoRaw]
    let total: Int
}

/// 通用 API 响应；data 在解密前为 base64 字符串，解密后替换为目标类型
struct JmApiResponse<T: Codable>: Codable {
    let code: Int
    let message: String
    let data: T?
}

struct Envelope<T: Codable>: Codable {
    let code: Int
    let message: String
    let data: String?
}

// ─── 应用状态模型 ───

struct UserSession: Codable {
    var uid: String = ""
    var username: String = ""
    var email: String = ""
    var photo: String = ""
    var coin: Int = 0
    var level: Int = 0
    var levelName: String = ""
    var albumFavorites: Int = 0
    var albumFavoritesMax: Int = 0
    var sessionToken: String = ""
    var isLoggedIn: Bool = false

    static func fromApiData(_ data: JmUserData) -> UserSession {
        return UserSession(
            uid: data.uid, username: data.username, email: data.email, photo: data.photo,
            coin: data.coin, level: data.level, levelName: data.levelName,
            albumFavorites: data.albumFavorites, albumFavoritesMax: data.albumFavoritesMax,
            sessionToken: data.sessionToken, isLoggedIn: true
        )
    }

    mutating func logout() {
        self = UserSession()
    }
}

enum DownloadStatus: String, Codable {
    case queued, downloading, paused, done, error

    var text: String {
        switch self {
        case .queued: return "等待中"
        case .downloading: return "下载中"
        case .paused: return "已暂停"
        case .done: return "已完成"
        case .error: return "失败"
        }
    }
}

struct DownloadTask: Codable, Identifiable {
    var taskId: String
    var albumId: Int
    var albumName: String
    var chapterName: String
    var photoId: String
    var scrambleId: Int
    var status: DownloadStatus
    var totalImages: Int
    var completedImages: Int
    var currentImageName: String = ""
    var errorMsg: String = ""
    var addTime: Int64

    var id: String { taskId }

    var progress: Int {
        return totalImages == 0 ? 0 : Int(floor(Double(completedImages) / Double(totalImages) * 100))
    }
}
