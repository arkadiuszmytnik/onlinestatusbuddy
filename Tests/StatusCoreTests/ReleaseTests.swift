import Foundation
import StatusCore
import Testing

@Test func versionsAreComparedByNumber() throws {
    let current = try #require(Version("0.9.0"))
    #expect(try #require(Version("v0.10.0")) > current)
    #expect(try #require(Version("1")) > current)
    #expect(try #require(Version("0.9")) == current)
    #expect(try #require(Version("v0.8.9")) < current)
    #expect(Version("v0.10.0")?.description == "0.10.0")
}

@Test(arguments: ["", "v", "nightly", "1.", ".1", "1..2", "1.2-beta", "-1", "1 .2", "1.12345678901", "vv1", "\u{0661}"])
func whatIsNoVersionIsNotTakenForOne(text: String) {
    #expect(Version(text) == nil)
}

private func finding(_ status: Int, _ body: String) -> Release.Finding {
    Release.finding(for: Version("0.1.0")!, status: status, body: Data(body.utf8))
}

@Test func onlyANewerReleaseIsOffered() {
    #expect(finding(200, #"{"tag_name":"v0.2.0","draft":false}"#) == .newer(Version("0.2.0")!))
    #expect(finding(200, #"{"tag_name":"v0.1.0"}"#) == .upToDate)
    #expect(finding(200, #"{"tag_name":"v0.0.9"}"#) == .upToDate)
}

@Test func anAnswerThatNamesNoReleaseSaysWhy() {
    #expect(finding(404, #"{"tag_name":"v9.0.0"}"#) == .refused(status: 404))
    #expect(finding(403, #"{"tag_name":"v9.0.0"}"#) == .refused(status: 403))
    #expect(finding(200, "<html>") == .unreadable)
    #expect(finding(200, #"{"tag_name":"nightly"}"#) == .unreadable)
    // The archive is looked for under v<version>, so a tag without the v could not be downloaded.
    #expect(finding(200, #"{"tag_name":"0.2.0"}"#) == .unreadable)
}

@Test func onlyThisProjectOnGitHubIsAskedAndToldNothingAboutTheMac() {
    let request = Release.request(from: Version("0.1.0")!)
    #expect(request.url?.absoluteString
        == "https://api.github.com/repos/arkadiuszmytnik/onlinestatusbuddy/releases/latest")
    #expect(request.value(forHTTPHeaderField: "User-Agent") == "OnlineStatusBuddy/0.1.0")
    #expect(request.value(forHTTPHeaderField: "Accept-Language") == "en")
    #expect(Release.archive(of: Version("v0.2.0")!).absoluteString
        == "https://github.com/arkadiuszmytnik/onlinestatusbuddy/releases/download/v0.2.0/OnlineStatusBuddy.zip")
}
