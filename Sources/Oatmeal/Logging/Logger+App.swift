import os

extension Logger {
    /// Creates a logger with the app's bundle ID as subsystem and the given module as category.
    /// Never log transcript text at `.default` level or above.
    init(category: String) {
        self.init(subsystem: AppInfo.bundleID, category: category)
    }
}
