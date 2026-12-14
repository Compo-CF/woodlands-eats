import Foundation

/// v3.2: sanity check before a downloaded catalog replaces the one on device.
enum CatalogGuard {
    /// Never accept fewer than this many spots, whatever is loaded now.
    static let absoluteMinimum = 1_000
    /// Reject a remote file that drops more than 10% of the current catalog in one go.
    static let maxShrink = 0.10

    static func accepts(remoteCount: Int, currentCount: Int) -> Bool {
        guard remoteCount >= absoluteMinimum else { return false }
        guard currentCount > 0 else { return true }
        return Double(remoteCount) >= Double(currentCount) * (1 - maxShrink)
    }
}
