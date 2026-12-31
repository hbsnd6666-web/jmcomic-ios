import Foundation

// 移植自 GPL-3.0 开源项目 YuanChu-Tec/JMComic-HarmonyOS (Tag JMComic1.1.1)
// 对应 entry/src/main/ets/common/Constants.ets

let SECTION_SOURCE_LATEST = "latest"
let SECTION_SOURCE_PROMOTE = "promote"
let MORE_FEED_PREFIX = "more:"

let DOMAIN_API_LIST: [String] = [
    "www.cdnhth.club",
    "www.cdngwc.cc",
    "www.cdnhth.net",
    "www.cdnbea.net"
]

let DOMAIN_IMAGE_LIST: [String] = [
    "cdn-msp.jmapiproxy1.cc",
    "cdn-msp.jmapiproxy2.cc",
    "cdn-msp2.jmapiproxy2.cc",
    "cdn-msp3.jmapiproxy2.cc",
    "cdn-msp.jmapinodeudzn.net",
    "cdn-msp3.jmapinodeudzn.net"
]

let PROT = "https://"

let APP_TOKEN_SECRET = "18comicAPP"
let APP_TOKEN_SECRET_2 = "18comicAPPContent"
let APP_DATA_SECRET = "185Hcomic3PAPP7R"
let APP_VERSION = "2.0.20"

let SCRAMBLE_220980 = 220980
let SCRAMBLE_268850 = 268850
let SCRAMBLE_421926 = 421926

let API_SEARCH = "/search"
let API_CATEGORIES_FILTER = "/categories/filter"
let API_ALBUM = "/album"
let API_CHAPTER = "/chapter"
let API_SCRAMBLE = "/chapter_view_template"
let API_FAVORITE = "/favorite"
let API_FAVORITE_FOLDER = "/favorite_folder"
let API_SETTING = "/setting"
let API_LOGIN = "/login"
let API_FORUM = "/forum"
let API_COMMENT = "/comment"
let API_WATCH_LIST = "/watch_list"

let APP_HEADERS_TEMPLATE: [String: String] = [
    "Accept-Encoding": "gzip, deflate",
    "user-agent": "Mozilla/5.0 (Linux; Android 9; V1938CT Build/PQ3A.190705.11211812; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/91.0.4472.114 Safari/537.36"
]

let APP_HEADERS_IMAGE: [String: String] = [
    "Accept": "image/avif,image/webp,image/apng,image/svg+xml,image/*,*/*;q=0.8",
    "X-Requested-With": "com.jiaohua_browser",
    "Referer": PROT + DOMAIN_API_LIST[0],
    "Accept-Language": "zh-CN,zh;q=0.9,en-US;q=0.8,en;q=0.7"
]

let PAGE_SIZE_SEARCH = 80
let PAGE_SIZE_FAVORITE = 20
let DEFAULT_RETRY_TIMES = 3
let IMAGE_SUFFIX_LIST = [".jpg", ".webp", ".png", ".gif"]

let CATEGORY_NAME_MAP: [String: String] = [
    "0": "最新", "doujin": "同人", "single": "单本", "short": "短篇",
    "another": "其他", "hanman": "韩漫", "meiman": "美漫",
    "doujin_cosplay": "Cosplay", "3D": "3D", "english_site": "英文站"
]

let ORDER_NAME_MAP: [String: String] = [
    "mr": "最新", "mv": "最多观看", "mp": "最多图片", "tf": "最多喜欢",
    "mv_m": "月排行", "mv_w": "周排行", "mv_t": "日排行"
]

let TIME_NAME_MAP: [String: String] = [
    "t": "今天", "w": "本周", "m": "本月", "a": "全部"
]
