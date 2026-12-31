import Foundation

/// The latest release of the project on GitHub, the only place that is ever asked.
public enum Release {
    public enum Finding: Equatable, Sendable {
        case upToDate
        case newer(Version)
        case refused(status: Int)
        case unreadable
    }

    private static let project = "arkadiuszmytnik/onlinestatusbuddy"

    /// Where the release workflow puts the app of a version.
    public static func archive(of version: Version) -> URL {
        URL(string: "https://github.com/\(project)/releases/download/v\(version)/OnlineStatusBuddy.zip")!
    }

    /// The question to GitHub. It names the version of the app and says nothing about the Mac: left
    /// alone, macOS would add its own version and the languages of the user.
    public static func request(from current: Version) -> URLRequest {
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(project)/releases/latest")!,
                                 cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("OnlineStatusBuddy/\(current)", forHTTPHeaderField: "User-Agent")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        return request
    }

    /// What the answer means for the version that is running. The tag needs its v, because the archive
    /// is looked for under it.
    public static func finding(for current: Version, status: Int, body: Data) -> Finding {
        struct Answer: Decodable { let tag_name: String }
        guard status == 200 else { return .refused(status: status) }
        guard let tag = try? JSONDecoder().decode(Answer.self, from: body).tag_name, tag.hasPrefix("v"),
              let latest = Version(tag) else { return .unreadable }
        return latest > current ? .newer(latest) : .upToDate
    }
}
