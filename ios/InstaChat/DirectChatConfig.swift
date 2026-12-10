import Foundation

/// Configuration and routing rules for InstaChat's direct messaging container.
enum DirectChatConfig {
    static let inboxURL = URL(string: "https://www.instagram.com/direct/inbox/")!

    private static let authPathMarkers = [
        "/accounts/",
        "/login",
        "/challenge/",
        "/two_factor/",
        "/consent/",
        "/captcha",
        "/oauth"
    ]

    /// Returns true if the URL points to a blocked feed/distraction page on Instagram.
    static func isBlockedDistractionURL(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        guard host == "instagram.com" || host.hasSuffix(".instagram.com") else {
            return false
        }

        let path = url.path.lowercased()

        // Never intercept authentication, 2FA, consent, or captcha verification routes
        if authPathMarkers.contains(where: { path.contains($0) }) {
            return false
        }

        // Block home feed (with or without query params), reels, explore, and notifications/activity
        if path.isEmpty || path == "/" {
            return true
        }

        return path.hasPrefix("/reels") ||
               path.hasPrefix("/explore") ||
               path.contains("/notifications") ||
               path.contains("/activity")
    }
}
