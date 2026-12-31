import Foundation
import CryptoKit
import CommonCrypto

// 对应 entry/src/main/ets/common/CryptoUtils.ets

enum CryptoUtils {
    static func timestamp() -> String {
        return String(Int(Date().timeIntervalSince1970))
    }

    static func md5Hex(_ input: String) -> String {
        let digest = MD5.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func tokenAndTokenparam(
        ts: String,
        secret: String = APP_TOKEN_SECRET,
        ver: String = APP_VERSION
    ) -> (token: String, tokenparam: String) {
        return (md5Hex(ts + secret), "\(ts),\(ver)")
    }

    static func tokenForScramble(ts: String) -> (token: String, tokenparam: String) {
        return tokenAndTokenparam(ts: ts, secret: APP_TOKEN_SECRET_2)
    }

    /// Base64 解码后 AES-256-ECB / PKCS7 解密；key 为 md5(ts + secret) 的 32 字节 ASCII hex
    static func decodeRespData(
        data: String,
        ts: String,
        secret: String = APP_DATA_SECRET
    ) throws -> String {
        guard let cipherData = Data(base64Encoded: data) else {
            throw NSError(domain: "CryptoUtils", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid base64 data"])
        }
        let keyBytes = Array(md5Hex(ts + secret).utf8)
        let outCapacity = cipherData.count + kCCBlockSizeAES128
        let outBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: outCapacity)
        defer { outBuffer.deallocate() }

        var outLength = 0
        let status: CCCryptorStatus = cipherData.withUnsafeBytes { raw in
            return CCCrypt(
                CCOperation(kCCDecrypt),
                CCAlgorithm(kCCAlgorithmAES),
                CCOptions(kCCOptionECBMode | kCCOptionPKCS7Padding),
                keyBytes, kCCKeySizeAES256, nil,
                raw.baseAddress, cipherData.count,
                outBuffer, outCapacity, &outLength
            )
        }
        guard status == kCCSuccess else {
            throw NSError(domain: "CryptoUtils", code: Int(status), userInfo: [NSLocalizedDescriptionKey: "AES decrypt failed: \(status)"])
        }
        let plain = Data(bytes: outBuffer, count: outLength)
        return String(data: plain, encoding: .utf8) ?? ""
    }
}
