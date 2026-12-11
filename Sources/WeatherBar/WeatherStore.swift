import SwiftUI
import AppKit
import ServiceManagement
import UserNotifications
import WeatherCore

@MainActor
final class WeatherStore: ObservableObject {
    @Published var locations: [Location] = []
    @Published var selectedID: String?
    @Published var snapshot: WeatherSnapshot?
    @Published var isLoading = false
    @Published var errorMessage: String?

    @Published var alerts: [SevereAlert] = []
    @Published var storms: [NearbyStorm] = []
    @Published var airQuality: AirQualitySnapshot?
    @Published var advisor = DressAdvisor() { didSet { persistAdvisor(); scheduleMorningSummary(); scheduleWeeklySummary(); scheduleTomorrowPreview() } }

    @Published var searchResults: [Location] = []
    @Published var searchError: String?
    @Published var isSearching = false

    @AppStorage("units") var unitsRaw = Units.imperial.rawValue { didSet { objectWillChange.send(); Task { await refresh() } } }
    @AppStorage("refreshMinutes") var refreshMinutes = 30 { didSet { objectWillChange.send(); scheduleTimer() } }
    @AppStorage("rainAlerts") var rainAlerts = false { didSet { objectWillChange.send(); if rainAlerts { requestNotificationAccess() } } }
    @AppStorage("severeAlerts") var severeAlerts = false { didSet { objectWillChange.send(); if severeAlerts { requestNotificationAccess() }; scheduleAlertPolling() } }
    /// "app" follows the main units; "imperial" / "metric" force °F / °C in the menu bar only.
    @AppStorage("menuBarUnit") var menuBarUnitRaw = "app" { didSet { objectWillChange.send() } }
    @AppStorage("windAlerts") var windAlerts = false { didSet { objectWillChange.send(); if windAlerts { requestNotificationAccess() } } }
    /// Gust threshold in mph (shown in the user's units in Settings).
    @AppStorage("windAlertMph") var windAlertMph = 30.0 { didSet { objectWillChange.send() } }
    @AppStorage("morningSummary") var morningSummary = false {
        didSet { objectWillChange.send(); if morningSummary { requestNotificationAccess() }; scheduleMorningSummary() }
    }
    /// Minutes after midnight, local time. Default 7:30 AM.
    @AppStorage("morningSummaryMinutes") var morningSummaryMinutes = 450 {
        didSet { objectWillChange.send(); scheduleMorningSummary() }
    }
    @AppStorage("tomorrowPreview") var tomorrowPreview = false {
        didSet { objectWillChange.send(); if tomorrowPreview { requestNotificationAccess() }; scheduleTomorrowPreview() }
    }
    /// Minutes after midnight, local time. Default 8:00 PM.
    @AppStorage("tomorrowPreviewMinutes") var tomorrowPreviewMinutes = 1200 {
        didSet { objectWillChange.send(); scheduleTomorrowPreview() }
    }
    @AppStorage("weeklySummary") var weeklySummary = false {
        didSet { objectWillChange.send(); if weeklySummary { requestNotificationAccess() }; scheduleWeeklySummary() }
    }
    /// 1 = Sunday … 7 = Saturday (Calendar weekday numbering). Default Sunday.
    @AppStorage("weeklySummaryWeekday") var weeklySummaryWeekday = 1 {
        didSet { objectWillChange.send(); scheduleWeeklySummary() }
    }
    /// Minutes after midnight, local time. Default 6:00 PM.
    @AppStorage("weeklySummaryMinutes") var weeklySummaryMinutes = 1080 {
        didSet { objectWillChange.send(); scheduleWeeklySummary() }
    }
    @AppStorage("tornadoAlerts") var tornadoAlerts = false {
        didSet { objectWillChange.send(); if tornadoAlerts { requestNotificationAccess() }; scheduleAlertPolling() }
    }
    @AppStorage("floodAlerts") var floodAlerts = false {
        didSet { objectWillChange.send(); if floodAlerts { requestNotificationAccess() }; scheduleAlertPolling() }
    }
    @AppStorage("winterAlerts") var winterAlerts = false {
        didSet { objectWillChange.send(); if winterAlerts { requestNotificationAccess() }; scheduleAlertPolling() }
    }
    @AppStorage("heatAlerts") var heatAlerts = false {
        didSet { objectWillChange.send(); if heatAlerts { requestNotificationAccess() }; scheduleAlertPolling() }
    }
    @AppStorage("airQualityAlerts") var airQualityAlerts = false {
        didSet { objectWillChange.send(); if airQualityAlerts { requestNotificationAccess() } }
    }
    /// US AQI at which the banner/notification appears: 101 (sensitive groups), 151 (unhealthy), 201 (very unhealthy).
    @AppStorage("airQualityThreshold") var airQualityThreshold = 101 { didSet { objectWillChange.send() } }
    @AppStorage("uvAlerts") var uvAlerts = false { didSet { objectWillChange.send(); if uvAlerts { requestNotificationAccess() } } }
    /// UV index at which to alert: 3 moderate, 6 high, 8 very high, 11 extreme.
    @AppStorage("uvThreshold") var uvThreshold = 6 { didSet { objectWillChange.send() } }
    @AppStorage("quietHoursEnabled") var quietHoursEnabled = false { didSet { objectWillChange.send() } }
    @AppStorage("quietStartMinutes") var quietStartMinutes = 22 * 60 { didSet { objectWillChange.send() } }
    @AppStorage("quietEndMinutes") var quietEndMinutes = 7 * 60 { didSet { objectWillChange.send() } }
    @AppStorage("freezeAlerts") var freezeAlerts = false { didSet { objectWillChange.send(); if freezeAlerts { requestNotificationAccess() } } }
    /// 32 = warn for freezing only; 36 = also warn for frost.
    @AppStorage("freezeThresholdF") var freezeThresholdF = 32 { didSet { objectWillChange.send() } }
    @AppStorage("rainSoonAlerts") var rainSoonAlerts = false {
        didSet { objectWillChange.send(); if rainSoonAlerts { requestNotificationAccess() }; scheduleAlertPolling() }
    }
    @AppStorage("fireWeatherAlerts") var fireWeatherAlerts = false {
        didSet { objectWillChange.send(); if fireWeatherAlerts { requestNotificationAccess() }; scheduleAlertPolling() }
    }
    @AppStorage("highWindAlerts") var highWindAlerts = false {
        didSet { objectWillChange.send(); if highWindAlerts { requestNotificationAccess() }; scheduleAlertPolling() }
    }
    @AppStorage("coastalAlerts") var coastalAlerts = false {
        didSet { objectWillChange.send(); if coastalAlerts { requestNotificationAccess() }; scheduleAlertPolling() }
    }
    @AppStorage("fogAlerts") var fogAlerts = false {
        didSet { objectWillChange.send(); if fogAlerts { requestNotificationAccess() }; scheduleAlertPolling() }
    }
    /// Forecast-based thunderstorm/lightning risk (not real-time strike detection).
    @AppStorage("lightningAlerts") var lightningAlerts = false {
        didSet { objectWillChange.send(); if lightningAlerts { requestNotificationAccess() }; scheduleAlertPolling() }
    }
    /// Also run the alerts for every saved location, not just the one shown.
    @AppStorage("monitorAllLocations") var monitorAllLocations = false {
        didSet { objectWillChange.send(); scheduleAlertPolling(); Task { await monitorOthers() } }
    }
    @AppStorage("hurricaneAlerts") var hurricaneAlerts = false { didSet { objectWillChange.send(); if hurricaneAlerts { requestNotificationAccess() } } }
    /// Notify/show storms within this many miles (shown in the user's units in Settings).
    @AppStorage("hurricaneRadiusMiles") var hurricaneRadiusMiles = 500.0 { didSet { objectWillChange.send(); Task { await refreshStorms() } } }
    @AppStorage("showMenuBarTemp") var showMenuBarTemp = true { didSet { objectWillChange.send() } }

    var units: Units { Units(rawValue: unitsRaw) ?? .imperial }
    var selected: Location? { locations.first { $0.id == selectedID } ?? locations.first }

    private let client = OpenMeteoClient()
    private let geocoder = Geocoder()
    private let alertClient = SevereAlertClient()
    private let nowcastClient = NowcastClient()
    private let airClient = AirQualityClient()
    private let hurricaneClient = HurricaneClient()
    private var alertTimer: Timer?
    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?

    init() {
        if let d = UserDefaults.standard.data(forKey: "locations"),
           let l = try? JSONDecoder().decode([Location].self, from: d) { locations = l }
        selectedID = UserDefaults.standard.string(forKey: "selectedID")
        if let d = UserDefaults.standard.data(forKey: "dressAdvisor"),
           let a = try? JSONDecoder().decode(DressAdvisor.self, from: d) { advisor = a }
        if locations.isEmpty {
            // St. Louis default until the user adds their own.
            let d = Location(name: "St. Louis", region: "Missouri", latitude: 38.627, longitude: -90.1994)
            locations = [d]; selectedID = d.id
        }
        scheduleTimer()
        scheduleAlertPolling()
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        Task { await refresh() }
    }

    private func persist() {
        if let d = try? JSONEncoder().encode(locations) { UserDefaults.standard.set(d, forKey: "locations") }
        UserDefaults.standard.set(selectedID, forKey: "selectedID")
    }

    private func persistAdvisor() {
        if let d = try? JSONEncoder().encode(advisor) { UserDefaults.standard.set(d, forKey: "dressAdvisor") }
    }

    private func scheduleTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: Double(max(5, refreshMinutes)) * 60, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
    }

    func refresh() async {
        guard let loc = selected else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let s = try await client.fetch(loc, units: units)
            // Ignore if the user switched location mid-flight.
            guard isSelected(loc) else { return }
            snapshot = s; errorMessage = nil
            await runChecks(s, loc)
            // Summaries describe the location you're looking at.
            scheduleMorningSummary()
            scheduleWeeklySummary()
            scheduleTomorrowPreview()
        } catch {
            errorMessage = (error as? URLError)?.code == .notConnectedToInternet
                ? "Offline" : error.localizedDescription
        }
        await monitorOthers()
    }

    /// Runs every notification check for one location using its fresh forecast.
    private func runChecks(_ s: WeatherSnapshot, _ loc: Location) async {
        zoneCache[loc.id] = s.timeZone
        maybeNotifyRain(s, location: loc)
        maybeNotifyWind(s, location: loc)
        maybeNotifyUV(s, location: loc)
        maybeNotifyFreeze(s, location: loc)
        await refreshAlerts(for: loc)
        await refreshStorms(for: loc)
        await refreshAirQuality(for: loc)
    }

    private var anyNotificationsEnabled: Bool {
        rainAlerts || windAlerts || uvAlerts || freezeAlerts || airQualityAlerts || hurricaneAlerts
            || nwsAlertsEnabled || nowcastAlertsEnabled
    }

    /// With "all saved locations" on, run the same checks for every other saved city.
    func monitorOthers() async {
        guard monitorAllLocations, anyNotificationsEnabled else { return }
        for loc in locations where !isSelected(loc) {
            if let s = try? await client.fetch(loc, units: units) { await runChecks(s, loc) }
        }
    }

    // MARK: Quiet hours

    var quietHours: QuietHours {
        QuietHours(enabled: quietHoursEnabled, startMinutes: quietStartMinutes, endMinutes: quietEndMinutes)
    }

    /// True when a notification should be held back right now. Urgent (life-threatening) alerts always pass.
    /// Held-back alerts are not marked as sent, so they go out after quiet hours end if still active.
    func isQuiet(urgent: Bool = false) -> Bool { !urgent && quietHours.contains(Date()) }

    // MARK: Freeze warning

    /// One heads-up per evening when tonight's low is at or below the chosen threshold.
    private func maybeNotifyFreeze(_ s: WeatherSnapshot, location: Location) {
        guard freezeAlerts, let alert = s.freezeAlert(thresholdF: Double(freezeThresholdF)), !isQuiet() else { return }
        let key = key("lastFreezeAlertDay", location), today = s.dayKey()
        guard UserDefaults.standard.string(forKey: key) != today else { return }
        UserDefaults.standard.set(today, forKey: key)
        let content = UNMutableNotificationContent()
        content.title = "🥶 \(alert.title) in \(location.name)"
        content.body = alert.body(timeZone: s.timeZone)
        content.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "freeze-alert:\(location.id)", content: content, trigger: nil))
    }

    // MARK: Rain alerts

    private static let renotifyInterval: TimeInterval = 6 * 3600

    private func requestNotificationAccess() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            if !granted { Task { @MainActor in self?.disableAllNotifications() } }
        }
    }

    /// Used when macOS notification permission is denied.
    private func disableAllNotifications() {
        rainAlerts = false; severeAlerts = false; windAlerts = false; morningSummary = false; weeklySummary = false
        tomorrowPreview = false; tornadoAlerts = false; floodAlerts = false; winterAlerts = false; heatAlerts = false
        airQualityAlerts = false; uvAlerts = false; freezeAlerts = false; rainSoonAlerts = false; hurricaneAlerts = false
        fireWeatherAlerts = false; highWindAlerts = false; coastalAlerts = false; fogAlerts = false; lightningAlerts = false
    }

    private func isSelected(_ loc: Location) -> Bool { loc.id == selected?.id }
    /// Dedup state is kept per location so alerts for several cities don't suppress each other.
    private func key(_ base: String, _ loc: Location) -> String { "\(base):\(loc.id)" }
    private var zoneCache: [String: TimeZone] = [:]
    private func zone(_ loc: Location) -> TimeZone { zoneCache[loc.id] ?? snapshot?.timeZone ?? .current }

    private var enabledCategories: Set<AlertCategory> {
        var set = Set<AlertCategory>()
        if tornadoAlerts { set.insert(.tornado) }
        if floodAlerts { set.insert(.flood) }
        if winterAlerts { set.insert(.winter) }
        if heatAlerts { set.insert(.heat) }
        if fireWeatherAlerts { set.insert(.fire) }
        if highWindAlerts { set.insert(.wind) }
        if coastalAlerts { set.insert(.coastal) }
        if fogAlerts { set.insert(.fog) }
        return set
    }

    private func maybeNotifyRain(_ s: WeatherSnapshot, location: Location) {
        guard rainAlerts,
              let alert = s.rainAlert(threshold: advisor.umbrellaYes) else { return }
        guard !isQuiet() else { return }
        let key = key("lastRainAlert", location)
        if let last = UserDefaults.standard.object(forKey: key) as? Date,
           Date().timeIntervalSince(last) < Self.renotifyInterval { return }
        UserDefaults.standard.set(Date(), forKey: key)
        let content = UNMutableNotificationContent()
        content.title = "\(alert.title) in \(location.name)"
        content.body = alert.body(timeZone: s.timeZone)
        content.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "rain-alert:\(location.id)", content: content, trigger: nil))
    }

    private func maybeNotifyWind(_ s: WeatherSnapshot, location: Location) {
        guard windAlerts, let alert = s.windAlert(thresholdMph: windAlertMph) else { return }
        guard !isQuiet() else { return }
        let key = key("lastWindAlert", location)
        if let last = UserDefaults.standard.object(forKey: key) as? Date,
           Date().timeIntervalSince(last) < Self.renotifyInterval { return }
        UserDefaults.standard.set(Date(), forKey: key)
        let content = UNMutableNotificationContent()
        content.title = "High winds in \(location.name)"
        content.body = alert.body(timeZone: s.timeZone)
        content.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "wind-alert:\(location.id)", content: content, trigger: nil))
    }

    // MARK: Morning summary

    /// (Re)schedules the next morning summary using the latest forecast. Called after every refresh,
    /// so the delivered text is at most one refresh interval old even if the app is asleep at fire time.
    func scheduleMorningSummary() {
        let center = UNUserNotificationCenter.current()
        let id = "morning-summary"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard morningSummary, let s = snapshot, let loc = selected else { return }

        let cal = Calendar.current
        var comps = DateComponents(hour: morningSummaryMinutes / 60, minute: morningSummaryMinutes % 60)
        guard let fire = cal.nextDate(after: Date(), matching: comps, matchingPolicy: .nextTime),
              let summary = s.morningSummary(for: fire, locationName: loc.name, advisor: advisor) else { return }

        comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let content = UNMutableNotificationContent()
        content.title = summary.title
        content.body = summary.body
        content.sound = .default
        center.add(UNNotificationRequest(identifier: id, content: content,
                                         trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))) { _ in }
    }

    // MARK: Tomorrow preview

    /// (Re)schedules the next evening preview from the latest forecast; see `scheduleMorningSummary`.
    func scheduleTomorrowPreview() {
        let center = UNUserNotificationCenter.current()
        let id = "tomorrow-preview"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard tomorrowPreview, let s = snapshot, let loc = selected else { return }

        let cal = Calendar.current
        var comps = DateComponents(hour: tomorrowPreviewMinutes / 60, minute: tomorrowPreviewMinutes % 60)
        guard let fire = cal.nextDate(after: Date(), matching: comps, matchingPolicy: .nextTime),
              let preview = s.tomorrowPreview(firedAt: fire, locationName: loc.name, advisor: advisor) else { return }

        comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let content = UNMutableNotificationContent()
        content.title = preview.title
        content.body = preview.body
        content.sound = .default
        center.add(UNNotificationRequest(identifier: id, content: content,
                                         trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))) { _ in }
    }

    // MARK: Weekly summary

    /// (Re)schedules the next weekly summary from the latest forecast; see `scheduleMorningSummary`.
    func scheduleWeeklySummary() {
        let center = UNUserNotificationCenter.current()
        let id = "weekly-summary"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard weeklySummary, let s = snapshot, let loc = selected else { return }

        let cal = Calendar.current
        var comps = DateComponents(hour: weeklySummaryMinutes / 60, minute: weeklySummaryMinutes % 60,
                                   weekday: weeklySummaryWeekday)
        guard let fire = cal.nextDate(after: Date(), matching: comps, matchingPolicy: .nextTime),
              let summary = s.weeklySummary(firedAt: fire, locationName: loc.name, advisor: advisor) else { return }

        comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let content = UNMutableNotificationContent()
        content.title = summary.title
        content.body = summary.body
        content.sound = .default
        center.add(UNNotificationRequest(identifier: id, content: content,
                                         trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))) { _ in }
    }

    /// Posts a sample notification; asks for permission first if needed. Returns a status message.
    func sendTestNotification() async -> String {
        let center = UNUserNotificationCenter.current()
        var settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            settings = await center.notificationSettings()
        }
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            return "Notifications are blocked — enable WeatherBar in System Settings › Notifications."
        }
        let content = UNMutableNotificationContent()
        content.title = "WeatherBar test"
        content.body = snapshot.map { "Alerts are working. \(advice(for: $0).umbrellaText)." } ?? "Alerts are working."
        content.sound = .default
        do {
            try await center.add(UNNotificationRequest(identifier: "test-\(UUID())", content: content, trigger: nil))
            return "Sent — check Notification Center."
        } catch { return "Couldn't send: \(error.localizedDescription)" }
    }

    private func advice(for s: WeatherSnapshot) -> DressAdvice { s.advice(advisor: advisor) }

    // MARK: Severe weather alerts (US, NWS)

    private func refreshAlerts(for loc: Location) async {
        // Failures keep the previous alerts; the forecast itself already succeeded.
        guard let fetched = try? await alertClient.fetch(for: loc) else { return }
        if isSelected(loc) { alerts = fetched }
        guard nwsAlertsEnabled else { return }
        let storeKey = key("notifiedAlertIDs", loc)
        let seen = Set(UserDefaults.standard.stringArray(forKey: storeKey) ?? [])
        let categories = enabledCategories
        var heldBack = Set<String>()
        for a in fetched where !seen.contains(a.id) {
            guard let route = a.route(enabled: categories, severeEnabled: severeAlerts) else { continue }
            if isQuiet(urgent: a.isLifeThreatening) { heldBack.insert(a.id); continue }
            let content = UNMutableNotificationContent()
            content.title = "\(route.emoji) \(a.event) — \(loc.name)"
            content.body = route.body
            content.sound = .default
            try? await UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "\(a.id):\(loc.id)", content: content, trigger: nil))
        }
        // Remember only currently active alerts so expired ones are forgotten.
        UserDefaults.standard.set(fetched.map(\.id).filter { !heldBack.contains($0) }, forKey: storeKey)
    }

    // MARK: Alert polling (tornado warnings are short-lived, so poll faster than the forecast)

    private var nwsAlertsEnabled: Bool {
        severeAlerts || tornadoAlerts || floodAlerts || winterAlerts || heatAlerts
            || fireWeatherAlerts || highWindAlerts || coastalAlerts || fogAlerts
    }
    private var nowcastAlertsEnabled: Bool { rainSoonAlerts || lightningAlerts }

    // MARK: 15-minute rain alert and thunderstorm (lightning-risk) alert

    private static let rainSoonInterval: TimeInterval = 90 * 60
    private static let lightningInterval: TimeInterval = 2 * 3600

    /// One 15-minute-data fetch drives both: "rain starting soon" and "thunderstorms nearby".
    private func checkNowcast(for loc: Location) async {
        guard nowcastAlertsEnabled, !isQuiet(),
              let nowcast = try? await nowcastClient.fetch(for: loc) else { return }

        if rainSoonAlerts, let alert = nowcast.alert() {
            let k = key("lastRainSoonAlert", loc)
            if (UserDefaults.standard.object(forKey: k) as? Date).map({ Date().timeIntervalSince($0) >= Self.rainSoonInterval }) ?? true {
                UserDefaults.standard.set(Date(), forKey: k)
                let content = UNMutableNotificationContent()
                content.title = "\(alert.isSnow ? "🌨️" : "🌧️") \(alert.title) — \(loc.name)"
                content.body = alert.body
                content.sound = .default
                try? await UNUserNotificationCenter.current().add(
                    UNNotificationRequest(identifier: "rain-soon:\(loc.id)", content: content, trigger: nil))
            }
        }
        if lightningAlerts, let t = nowcast.thunderAlert() {
            let k = key("lastLightningAlert", loc)
            if (UserDefaults.standard.object(forKey: k) as? Date).map({ Date().timeIntervalSince($0) >= Self.lightningInterval }) ?? true {
                UserDefaults.standard.set(Date(), forKey: k)
                let content = UNMutableNotificationContent()
                content.title = "⛈️ Thunderstorms nearby — \(loc.name)"
                content.body = t.body
                content.sound = .default
                try? await UNUserNotificationCenter.current().add(
                    UNNotificationRequest(identifier: "lightning:\(loc.id)", content: content, trigger: nil))
            }
        }
    }

    private func scheduleAlertPolling() {
        alertTimer?.invalidate(); alertTimer = nil
        guard nwsAlertsEnabled || nowcastAlertsEnabled else { return }
        alertTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let targets = self.monitorAllLocations ? self.locations : (self.selected.map { [$0] } ?? [])
                for loc in targets {
                    if self.nwsAlertsEnabled { await self.refreshAlerts(for: loc) }
                    if self.nowcastAlertsEnabled { await self.checkNowcast(for: loc) }
                }
            }
        }
    }

    // MARK: UV index

    /// One notification per local day, while that day's UV peak is still ahead.
    private func maybeNotifyUV(_ s: WeatherSnapshot, location: Location) {
        guard uvAlerts, let alert = s.uvAlert(threshold: Double(uvThreshold)) else { return }
        guard !isQuiet() else { return }
        let key = key("lastUVAlertDay", location)
        let today = s.dayKey()
        guard UserDefaults.standard.string(forKey: key) != today else { return }
        UserDefaults.standard.set(today, forKey: key)
        let content = UNMutableNotificationContent()
        content.title = "☀️ \(alert.category.title) UV today in \(location.name)"
        content.body = alert.body(timeZone: s.timeZone)
        content.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "uv-alert:\(location.id)", content: content, trigger: nil))
    }

    // MARK: Air quality / wildfire smoke

    private func refreshAirQuality(for loc: Location) async {
        guard let aq = try? await airClient.fetch(for: loc) else { return }
        if isSelected(loc) { airQuality = aq }
        guard airQualityAlerts,
              let alert = aq.alert(threshold: Double(airQualityThreshold)) else {
            // Air cleared: forget the last alert level so the next episode notifies again.
            if airQualityAlerts { UserDefaults.standard.removeObject(forKey: key("lastAirAlertLevel", loc)) }
            return
        }
        // Notify on a new episode, or when the category worsens within one; otherwise stay quiet.
        guard !isQuiet() else { return }
        let levelKey = key("lastAirAlertLevel", loc), dateKey = key("lastAirAlertDate", loc)
        let level = alert.reading.category.rawValue
        let prevLevel = UserDefaults.standard.object(forKey: levelKey) as? Int
        let prevDate = UserDefaults.standard.object(forKey: dateKey) as? Date
        let stale = prevDate.map { Date().timeIntervalSince($0) > 12 * 3600 } ?? true
        guard prevLevel == nil || level > (prevLevel ?? 0) || stale else { return }
        UserDefaults.standard.set(level, forKey: levelKey)
        UserDefaults.standard.set(Date(), forKey: dateKey)

        let content = UNMutableNotificationContent()
        content.title = "\(alert.title) in \(loc.name)"
        content.body = alert.body(timeZone: zone(loc))
        content.sound = .default
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "air-quality:\(loc.id)", content: content, trigger: nil))
    }

    // MARK: Hurricane tracker (NHC)

    func refreshStorms(for location: Location? = nil) async {
        guard let loc = location ?? selected, let all = try? await hurricaneClient.fetch() else { return }
        let near = HurricaneClient.nearby(all, to: loc, radiusMiles: hurricaneRadiusMiles)
        if isSelected(loc) { storms = near }
        guard hurricaneAlerts, !isQuiet() else { return }
        let storeKey = key("notifiedStormStages", loc)
        let seen = Set(UserDefaults.standard.stringArray(forKey: storeKey) ?? [])
        for n in near where !seen.contains(n.storm.stageKey) {
            let content = UNMutableNotificationContent()
            content.title = "🌀 \(n.storm.title)"
            content.body = n.summary(locationName: loc.name, units: units)
            content.sound = .default
            try? await UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "storm-\(n.storm.stageKey):\(loc.id)", content: content, trigger: nil))
        }
        UserDefaults.standard.set(near.map(\.storm.stageKey), forKey: storeKey)
    }

    func select(_ loc: Location) {
        selectedID = loc.id; snapshot = nil; alerts = []; storms = []; airQuality = nil; persist()
        Task { await refresh() }
    }

    func add(_ loc: Location) {
        if !locations.contains(where: { $0.id == loc.id }) { locations.append(loc) }
        searchResults = []; searchError = nil
        select(loc)
    }

    func remove(_ loc: Location) {
        guard locations.count > 1 else { return }
        locations.removeAll { $0.id == loc.id }
        if selectedID == loc.id { select(locations[0]) } else { persist() }
    }

    func search(_ q: String) async {
        let t = q.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        isSearching = true; searchError = nil
        defer { isSearching = false }
        do {
            searchResults = try await geocoder.search(t)
            if searchResults.isEmpty { searchError = "No matches for “\(t)”" }
            else if searchResults.count == 1, LocationQuery.classify(t) != .city(t) { add(searchResults[0]) }
        } catch {
            searchResults = []; searchError = error.localizedDescription
        }
    }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do { newValue ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
            catch { errorMessage = "Launch at login needs the bundled .app" }
            objectWillChange.send()
        }
    }

    /// Hover text for the menu bar item: conditions plus today's dress/umbrella advice.
    var tooltip: String {
        guard let s = snapshot, let loc = selected else { return "WeatherBar" }
        let a = s.advice(advisor: advisor)
        var lines = ["\(loc.name): \(Int(s.current.temperature.rounded()))\(s.units.tempUnit), \(s.current.condition.text)",
                     "Wear: \(a.level.title)"]
        if !a.accessories.isEmpty { lines[1] += " — " + a.accessories.joined(separator: ", ") }
        lines.append(a.umbrellaText)
        return lines.joined(separator: "\n")
    }

    var menuBarTitle: String {
        guard showMenuBarTemp, let s = snapshot else { return "" }
        let target = Units(rawValue: menuBarUnitRaw) ?? units
        let t = s.units.convert(s.current.temperature, to: target)
        // Add the letter only when it differs from the unit used elsewhere, so it isn't ambiguous.
        let suffix = target == s.units ? "" : (target == .imperial ? "F" : "C")
        return "\(Int(t.rounded()))°\(suffix)"
    }
}
