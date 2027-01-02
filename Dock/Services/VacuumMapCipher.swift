import CommonCrypto
import CryptoKit
import Foundation

/// Abre los mapas que los robots mandan cifrados con AES, que son casi todos los recientes.
///
/// La clave viene con cada mapa. Lo que no dice es con qué texto empieza el cifrado, que depende del modelo. Son pocos y
/// públicos (https://github.com/Tasshack/dreame-vacuum), así que se prueban todos en vez de llevar la lista de modelos.
enum VacuumMapCipher {
    private static let starts = [
        "3F0ji4ufBMaH1ThM", "4sCv3Q2BtbWVBIB2", "6PFiLPYMHLylp7RR", "8qnS9dqgT3CppGe1", "FmnfaI2pbem0k75t",
        "NRwnBj5FsNPgBNbT", "OFULk9To37qRdXY3", "RNO4p35b2QKaovHC", "dndRQ3z8ACjDdDMo", "nf3Zi2Mq8jD5AAOm",
        "ojxGnogHfVuefVfx", "qFKhvoAqRFTPfKN6", "wRy05fYLQJMRH6Mj"
    ]

    /// Lo que sale con cada uno. Solo cambian los primeros 16 bytes, y solo uno tiene sentido.
    static func openings(of data: Data, key: String) -> [Data] {
        let digest = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        guard let opened = decrypted(data, key: Data(digest.prefix(kCCKeySizeAES256).utf8)) else { return [] }
        return starts.map { start in
            Data(zip(opened, start.utf8).map { $0 ^ $1 }) + opened.dropFirst(kCCBlockSizeAES128)
        }
    }

    private static func decrypted(_ data: Data, key: Data) -> Data? {
        let size = data.count - data.count % kCCBlockSizeAES128
        guard size > 0 else { return nil }
        var output = [UInt8](repeating: 0, count: size)
        var written = 0
        let status = CCCrypt(
            CCOperation(kCCDecrypt), CCAlgorithm(kCCAlgorithmAES), 0, [UInt8](key), key.count, nil, [UInt8](data), size,
            &output, size, &written
        )
        return status == kCCSuccess && written == size ? Data(output) : nil
    }
}
