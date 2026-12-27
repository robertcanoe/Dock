import Foundation

/// Guarda secretos. Los tests lo sustituyen por uno en memoria.
protocol SecretStoring: Sendable {
    func read(_ name: String) -> String?
    /// Con `nil`, lo borra.
    func save(_ secret: String?, as name: String) throws
}
