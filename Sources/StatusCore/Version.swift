/// A version as releases are numbered, such as 0.2.0. The tag of a release puts a v in front.
/// Anything else is no version, so that a tag of another kind is never taken for a newer release.
public struct Version: Comparable, CustomStringConvertible, Sendable {
    private let parts: [Int]
    /// The version without the v.
    public let description: String

    public init?(_ text: String) {
        let numbers = text.hasPrefix("v") ? String(text.dropFirst()) : text
        var parts: [Int] = []
        for piece in numbers.split(separator: ".", omittingEmptySubsequences: false) {
            // Plain digits, and few enough of them for an Int.
            guard (1...9).contains(piece.count), piece.allSatisfy({ ("0"..."9").contains($0) }),
                  let number = Int(piece) else { return nil }
            parts.append(number)
        }
        // 1.0 and 1 are the same version.
        while parts.last == 0 { parts.removeLast() }
        self.parts = parts
        description = numbers
    }

    public static func == (left: Version, right: Version) -> Bool { left.parts == right.parts }

    public static func < (left: Version, right: Version) -> Bool {
        left.parts.lexicographicallyPrecedes(right.parts)
    }
}
