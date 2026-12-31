import Foundation
#if canImport(CommonCrypto)
import CommonCrypto
#endif

// 对应 entry/src/main/ets/common/CryptoUtils.ets

enum CryptoUtils {
    static func timestamp() -> String {
        return String(Int(Date().timeIntervalSince1970))
    }

    /// 纯 Swift RFC 1321 MD5，避免依赖 CryptoKit / CommonCrypto 模块映射
    static func md5Hex(_ input: String) -> String {
        var message = Array(input.utf8)
        let bitLength = UInt64(message.count) * 8
        message.append(0x80)
        while message.count % 64 != 56 { message.append(0) }
        for i in 0..<8 {
            message.append(UInt8((bitLength >> (8 * i)) & 0xff))
        }

        let shifts: [Int] = [
            7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
            5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
            4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
            6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21
        ]
        let constants: [UInt32] = (0..<64).map {
            UInt32(floor(abs(sin(Double($0 + 1))) * 4294967296.0))
        }

        var a0: UInt32 = 0x67452301
        var b0: UInt32 = 0xefcdab89
        var c0: UInt32 = 0x98badcfe
        var d0: UInt32 = 0x10325476

        for chunk in stride(from: 0, to: message.count, by: 64) {
            var m = [UInt32](repeating: 0, count: 16)
            for j in 0..<16 {
                let o = chunk + j * 4
                m[j] = UInt32(message[o])
                    | (UInt32(message[o + 1]) << 8)
                    | (UInt32(message[o + 2]) << 16)
                    | (UInt32(message[o + 3]) << 24)
            }
            var a = a0, b = b0, c = c0, d = d0
            for i in 0..<64 {
                let f: UInt32
                let g: Int
                switch i {
                case 0..<16:
                    f = (b & c) | (~b & d)
                    g = i
                case 16..<32:
                    f = (d & b) | (~d & c)
                    g = (5 * i + 1) % 16
                case 32..<48:
                    f = b ^ c ^ d
                    g = (3 * i + 5) % 16
                default:
                    f = c ^ (b | ~d)
                    g = (7 * i) % 16
                }
                let sum = a &+ f &+ constants[i] &+ m[g]
                let rotated = (sum &<< shifts[i]) | (sum &>> (32 - shifts[i]))
                a = d
                d = c
                c = b
                b = b &+ rotated
            }
            a0 = a0 &+ a
            b0 = b0 &+ b
            c0 = c0 &+ c
            d0 = d0 &+ d
        }

        func hex(_ value: UInt32) -> String {
            var out = ""
            for shift in stride(from: 0, to: 32, by: 8) {
                out += String(format: "%02x", (value >> shift) & 0xff)
            }
            return out
        }
        return hex(a0) + hex(b0) + hex(c0) + hex(d0)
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
        #if canImport(CommonCrypto)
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
        #else
        _ = keyBytes
        throw NSError(domain: "CryptoUtils", code: -2, userInfo: [NSLocalizedDescriptionKey: "CommonCrypto unavailable"])
        #endif
    }
}
