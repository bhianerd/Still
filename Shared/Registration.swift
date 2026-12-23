import Foundation

enum Registration {
    static func accepts(_ url: URL) -> Bool {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme == "https", parts.host == "stilldesk-link.vercel.app",
              parts.user == nil, parts.password == nil, parts.port == nil,
              parts.path == "/meta" || parts.path.hasPrefix("/meta/") else { return false }
        return true
    }
}
