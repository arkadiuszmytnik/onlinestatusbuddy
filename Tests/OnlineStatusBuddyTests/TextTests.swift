import Foundation
import Testing
@testable import OnlineStatusBuddy

private func strings(_ language: String) throws -> [String: String] {
    let file = URL(filePath: #filePath).deletingLastPathComponent()
        .appending(path: "../../packaging/Resources/\(language).lproj/Localizable.strings")
    return try #require(NSDictionary(contentsOf: file) as? [String: String])
}

@Test(arguments: ["en", "pl"]) func everyTextIsThereAndNothingElse(language: String) throws {
    #expect(Set(try strings(language).keys) == Set(Text.allCases.map(\.rawValue)))
}

@Test func polishIsTranslatedAndEnglishIsTheKey() throws {
    for (key, text) in try strings("en") { #expect(text == key) }
    for (key, text) in try strings("pl") { #expect(text != key && !text.isEmpty) }
}
