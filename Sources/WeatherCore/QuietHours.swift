import Foundation

/// A daily window during which non-urgent notifications are held back.
public struct QuietHours: Sendable, Equatable {
    public var enabled: Bool
    public var startMinutes: Int   // minutes after midnight
    public var endMinutes: Int

    public init(enabled: Bool = false, startMinutes: Int = 22 * 60, endMinutes: Int = 7 * 60) {
        self.enabled = enabled; self.startMinutes = startMinutes; self.endMinutes = endMinutes
    }

    /// True when `date` falls inside the window. Handles windows that cross midnight (e.g. 10 PM – 7 AM).
    public func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        guard enabled, startMinutes != endMinutes else { return false }
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return startMinutes < endMinutes ? (m >= startMinutes && m < endMinutes)
                                         : (m >= startMinutes || m < endMinutes)
    }
}
