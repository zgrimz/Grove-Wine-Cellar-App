import Foundation
import os

/// App-wide logging: one `os.Logger` per ``Category``, visible in Console.app and Xcode.
///
/// Messages are logged `.public`, so **never pass user content or secrets**: no API keys, no
/// provider response bodies (they can quote the request back, and the request carries the user's
/// photo and cellar), no wine notes. Status codes, error codes and what the app was doing only.
enum AppLog {
    /// Log subsystem, following the bundle identifier.
    static let subsystem = Bundle.main.bundleIdentifier ?? "GroveWineCellar"

    /// The areas of the app that log, so Console.app can filter by category.
    enum Category: String, CaseIterable {
        /// Launch, Keychain, lifecycle.
        case app
        /// Label scanning, pairing and the provider clients.
        case ai
        /// Core Data and stored photos.
        case data
    }

    static func info(_ category: Category, _ message: String) {
        logger(category).info("\(message, privacy: .public)")
    }

    static func error(_ category: Category, _ message: String) {
        logger(category).error("\(message, privacy: .public)")
    }

    /// Logs the error's domain and code only. A localized description can carry a URL or a path.
    static func error(_ category: Category, _ message: String, _ error: Error) {
        logger(category).error("\(message, privacy: .public) (\(bounded(error), privacy: .public))")
    }

    /// An error as its domain and code: the only form of an error that is safe to log or share.
    static func bounded(_ error: Error) -> String {
        let nsError = error as NSError
        return "\(nsError.domain) \(nsError.code)"
    }

    private static func logger(_ category: Category) -> Logger {
        Logger(subsystem: subsystem, category: category.rawValue)
    }
}
