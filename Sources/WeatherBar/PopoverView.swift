import SwiftUI
import WeatherCore

enum Pane { case weather, addLocation, settings }

struct PopoverView: View {
    @EnvironmentObject var store: WeatherStore
    @State private var pane: Pane = .weather

    var body: some View {
        VStack(spacing: 0) {
            switch pane {
            case .weather: WeatherPane()
            case .addLocation: AddLocationPane(done: { pane = .weather })
            case .settings: SettingsPane(done: { pane = .weather })
            }
            Divider()
            FooterBar(pane: $pane)
        }
        .frame(width: 360)
        .background(Theme.bg)
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
        .onAppear { Task { await store.refresh() } }
    }
}

struct WeatherPane: View {
    @EnvironmentObject var store: WeatherStore

    var body: some View {
        ScrollView {
            if let s = store.snapshot {
                VStack(alignment: .leading, spacing: 0) {
                    AlertsBanner(alerts: store.alerts)
                    AirQualityBanner(aq: store.airQuality, threshold: Double(store.airQualityThreshold))
                    StormBanner(storms: store.storms, units: store.units, locationName: store.selected?.name ?? "")
                    HeaderView(snap: s)
                    Rectangle().fill(Theme.mint).frame(height: 4)
                    VStack(alignment: .leading, spacing: 16) {
                        DressCard(advice: s.advice(advisor: store.advisor), units: s.units)
                        HourlyStrip(snap: s)
                        DailyList(snap: s)
                        if let e = store.errorMessage {
                            Label("\(e) — showing last update", systemImage: "wifi.slash")
                                .font(.caption).foregroundStyle(.orange)
                        }
                        Text("Updated \(s.fetchedAt.formatted(date: .omitted, time: .shortened)) · Open-Meteo")
                            .font(.caption2).foregroundStyle(Theme.secondary)
                    }
                    .padding(14)
                }
            } else {
                VStack(spacing: 10) {
                    if let e = store.errorMessage {
                        Image(systemName: "exclamationmark.triangle").font(.largeTitle)
                        Text(e).multilineTextAlignment(.center)
                        Button("Retry") { Task { await store.refresh() } }
                    } else { ProgressView(); Text("Loading weather…").foregroundStyle(Theme.secondary) }
                }
                .frame(maxWidth: .infinity, minHeight: 240)
            }
        }
        .frame(height: 580)
    }
}

struct HeaderView: View {
    let snap: WeatherSnapshot
    var body: some View {
        let c = snap.current
        VStack(spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: c.condition.symbol(isDay: c.isDay))
                    .font(.system(size: 36)).symbolRenderingMode(.multicolor).frame(width: 46)
                Text("\(Int(c.temperature.rounded()))°").font(.system(size: 68, weight: .medium))
                Spacer()
                VStack(alignment: .leading, spacing: 3) {
                    stat("FEELS LIKE", "\(Int(c.feelsLike.rounded()))°", Theme.temp(c.feelsLike, snap.units))
                    stat("PRECIP", "\(Int((snap.days.first?.precipProbability ?? 0).rounded()))%", Theme.rain)
                    stat("WIND", "\(Int(c.windSpeed.rounded())) (\(Int(c.windGust.rounded()))) \(c.windCompass)", .white)
                    stat("HUMIDITY", "\(Int(c.humidity.rounded()))%", .white)
                    if let uv = snap.days.first?.uvIndexMax, uv > 0 {
                        stat("UV PEAK", "\(Int(uv.rounded())) \(UVCategory(index: uv).title)", Theme.uv(uv))
                    }
                }.font(.system(size: 12, weight: .semibold))
            }
            Text(c.condition.text + (c.isDay ? " today" : " tonight")).font(.title3.weight(.bold))
            if let d = snap.days.first, let sr = d.sunrise, let ss = d.sunset {
                HStack(spacing: 10) {
                    Label(clock(sr, snap.timeZone), systemImage: "sunrise.fill").foregroundStyle(Theme.hot)
                    Label(clock(ss, snap.timeZone), systemImage: "sunset.fill").foregroundStyle(Color(red: 1, green: 0.55, blue: 0.55))
                    Text("\(Int(d.high.rounded()))°↑").foregroundStyle(Theme.temp(d.high, snap.units))
                    Text("\(Int(d.low.rounded()))°↓").foregroundStyle(Theme.temp(d.low, snap.units))
                }
                .font(.system(size: 12, weight: .semibold))
            }
        }
        .padding(.horizontal, 14).padding(.top, 18).padding(.bottom, 14)
        .frame(maxWidth: .infinity)
        .background(LinearGradient(colors: Theme.sky(c.condition, isDay: c.isDay), startPoint: .top, endPoint: .bottom))
        .shadow(radius: 0)
    }
    func stat(_ k: String, _ v: String, _ color: Color) -> some View {
        HStack(spacing: 5) { Text(k).foregroundStyle(.white.opacity(0.75)); Text(v).foregroundStyle(color) }
    }
}

struct DressCard: View {
    let advice: DressAdvice
    let units: Units
    var body: some View {
        let tint = Theme.level(advice.level)
        let umbrellaTint: Color = advice.umbrella == .no ? Color.white.opacity(0.6) : Color(red: 0.4, green: 0.75, blue: 1.0)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: advice.level.symbol).font(.title2).foregroundStyle(tint).frame(width: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Wear: \(advice.level.title)").font(.headline).foregroundStyle(tint)
                    Text(advice.reason).font(.caption).foregroundStyle(Theme.secondary)
                }
            }
            if !advice.accessories.isEmpty {
                HStack(spacing: 6) {
                    ForEach(advice.accessories, id: \.self) { a in
                        Text(a).font(.caption.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 3)
                            .background(tint.opacity(0.22), in: Capsule()).foregroundStyle(tint)
                    }
                }
            }
            HStack(spacing: 10) {
                Image(systemName: advice.umbrella.symbol).font(.title3).foregroundStyle(umbrellaTint).frame(width: 30)
                Text(advice.umbrellaText).font(.callout.weight(.medium)).foregroundStyle(advice.umbrella == .no ? Theme.secondary : umbrellaTint)
            }
            .padding(8).frame(maxWidth: .infinity, alignment: .leading)
            .background(umbrellaTint.opacity(advice.umbrella == .no ? 0.08 : 0.18), in: RoundedRectangle(cornerRadius: 8))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(tint.opacity(0.5), lineWidth: 1))
    }
}

struct HourlyStrip: View {
    let snap: WeatherSnapshot
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Array(snap.upcomingHours().enumerated()), id: \.element.id) { i, h in
                    VStack(spacing: 5) {
                        Text(hourLabel(h.time, snap.timeZone))
                            .font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.secondary)
                        Image(systemName: h.condition.symbol(isDay: h.isDay)).symbolRenderingMode(.multicolor).font(.title3)
                        Text("\(Int(h.temperature.rounded()))°")
                            .font(.system(size: i == 0 ? 17 : 15, weight: i == 0 ? .heavy : .semibold).monospacedDigit())
                            .foregroundStyle(Theme.temp(h.temperature, snap.units))
                        Text(h.precipProbability >= 10 ? "\(Int(h.precipProbability))%" : "·")
                            .font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.precip(h.precipProbability))
                    }
                    .frame(minWidth: 34)
                }
            }
            .padding(.vertical, 6).padding(.horizontal, 4)
        }
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct DailyList: View {
    let snap: WeatherSnapshot
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(snap.days.prefix(7).enumerated()), id: \.element.id) { i, d in
                HStack(spacing: 8) {
                    Image(systemName: d.condition.symbol()).symbolRenderingMode(.multicolor).font(.title3).frame(width: 28)
                    Text(i == 0 ? "Today" : weekday(d.date)).font(.system(size: 14, weight: .bold))
                        .lineLimit(1).minimumScaleFactor(0.8).frame(width: 76, alignment: .leading)
                    Text(d.condition.text).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1).minimumScaleFactor(0.75)
                    Spacer()
                    Text("\(Int(d.high.rounded()))↑").foregroundStyle(Theme.temp(d.high, snap.units))
                    Text("\(Int(d.low.rounded()))↓").foregroundStyle(Theme.temp(d.low, snap.units))
                    Text("\(Int(d.precipProbability))%").font(.caption.weight(.bold))
                        .foregroundStyle(Theme.precip(d.precipProbability)).frame(width: 34, alignment: .trailing)
                }
                .font(.system(size: 14, weight: .semibold).monospacedDigit())
                .padding(.vertical, 7).padding(.horizontal, 10)
                .background(i % 2 == 0 ? Color.white.opacity(0.07) : Color.clear)
            }
        }
        .background(Theme.card.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    func weekday(_ d: Date) -> String {
        var f = Date.FormatStyle().weekday(.wide); f.timeZone = snap.timeZone
        return d.formatted(f)
    }
}

struct FooterBar: View {
    @EnvironmentObject var store: WeatherStore
    @Binding var pane: Pane

    var body: some View {
        HStack {
            Menu {
                ForEach(store.locations) { loc in
                    Button { store.select(loc); pane = .weather } label: {
                        Label(loc.displayName, systemImage: loc.id == store.selected?.id ? "checkmark" : "")
                    }
                }
                Divider()
                Button("Add location…") { pane = .addLocation }
                if store.locations.count > 1, let cur = store.selected {
                    Button("Remove \(cur.name)", role: .destructive) { store.remove(cur) }
                }
            } label: {
                Text(store.selected?.displayName ?? "Location").font(.headline).lineLimit(1)
            }
            .menuStyle(.borderlessButton).fixedSize()
            Spacer()
            if store.isLoading { ProgressView().controlSize(.small) }
            Button { Task { await store.refresh() } } label: { Image(systemName: "arrow.clockwise") }
                .buttonStyle(.plain).help("Refresh")
            Button { pane = pane == .settings ? .weather : .settings } label: { Image(systemName: "gearshape.fill") }
                .buttonStyle(.plain).help("Settings")
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }
}

struct AddLocationPane: View {
    @EnvironmentObject var store: WeatherStore
    let done: () -> Void
    @State private var query = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Add location").font(.headline)
            HStack {
                TextField("City or ZIP code", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await store.search(query) } }
                Button("Search") { Task { await store.search(query) } }.disabled(query.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if store.isSearching { ProgressView().controlSize(.small) }
            if let e = store.searchError { Text(e).font(.caption).foregroundStyle(.red) }
            ForEach(store.searchResults) { loc in
                Button { store.add(loc); done() } label: {
                    HStack { Image(systemName: "mappin.circle"); Text(loc.displayName); Spacer() }
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            Spacer()
            Button("Cancel", action: done)
        }
        .padding(14).frame(height: 580, alignment: .top)
    }
}

struct SettingsPane: View {
    @EnvironmentObject var store: WeatherStore
    let done: () -> Void

    var body: some View {
        Form {
            Picker("Units", selection: Binding(get: { store.units }, set: { store.unitsRaw = $0.rawValue })) {
                Text("°F, mph").tag(Units.imperial); Text("°C, km/h").tag(Units.metric)
            }
            Picker("Refresh every", selection: Binding(get: { store.refreshMinutes }, set: { store.refreshMinutes = $0 })) {
                Text("15 minutes").tag(15); Text("30 minutes").tag(30); Text("60 minutes").tag(60)
            }
            Picker("Menu bar unit", selection: Binding(get: { store.menuBarUnitRaw }, set: { store.menuBarUnitRaw = $0 })) {
                Text("Same as app").tag("app"); Text("°F").tag(Units.imperial.rawValue); Text("°C").tag(Units.metric.rawValue)
            }.disabled(!store.showMenuBarTemp)
            Toggle("Show temperature in menu bar", isOn: Binding(get: { store.showMenuBarTemp }, set: { store.showMenuBarTemp = $0 }))
            Toggle("Daily morning summary", isOn: Binding(get: { store.morningSummary }, set: { store.morningSummary = $0 }))
            if store.morningSummary {
                DatePicker("Send at", selection: Binding(
                    get: { Calendar.current.date(bySettingHour: store.morningSummaryMinutes / 60,
                                                 minute: store.morningSummaryMinutes % 60, second: 0, of: Date()) ?? Date() },
                    set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                           store.morningSummaryMinutes = (c.hour ?? 7) * 60 + (c.minute ?? 30) }),
                    displayedComponents: .hourAndMinute)
            }
            Toggle("Tomorrow preview (evening)", isOn: Binding(get: { store.tomorrowPreview }, set: { store.tomorrowPreview = $0 }))
            if store.tomorrowPreview {
                minutesPicker("Send at", Binding(get: { store.tomorrowPreviewMinutes }, set: { store.tomorrowPreviewMinutes = $0 }))
            }
            Toggle("Weekly forecast summary", isOn: Binding(get: { store.weeklySummary }, set: { store.weeklySummary = $0 }))
            if store.weeklySummary {
                Picker("Day", selection: Binding(get: { store.weeklySummaryWeekday }, set: { store.weeklySummaryWeekday = $0 })) {
                    ForEach(Array(Calendar.current.weekdaySymbols.enumerated()), id: \.offset) { i, n in Text(n).tag(i + 1) }
                }
                DatePicker("Send at", selection: Binding(
                    get: { Calendar.current.date(bySettingHour: store.weeklySummaryMinutes / 60,
                                                 minute: store.weeklySummaryMinutes % 60, second: 0, of: Date()) ?? Date() },
                    set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                           store.weeklySummaryMinutes = (c.hour ?? 18) * 60 + (c.minute ?? 0) }),
                    displayedComponents: .hourAndMinute)
            }
            Toggle("Quiet hours (hold back notifications)", isOn: Binding(get: { store.quietHoursEnabled }, set: { store.quietHoursEnabled = $0 }))
            if store.quietHoursEnabled {
                minutesPicker("From", Binding(get: { store.quietStartMinutes }, set: { store.quietStartMinutes = $0 }))
                minutesPicker("Until", Binding(get: { store.quietEndMinutes }, set: { store.quietEndMinutes = $0 }))
                Text("Tornado and flash flood warnings still come through. Held-back alerts are sent when quiet hours end if still active.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Toggle("Freeze warning (evening heads-up)", isOn: Binding(get: { store.freezeAlerts }, set: { store.freezeAlerts = $0 }))
            if store.freezeAlerts {
                Picker("Warn when overnight low is", selection: Binding(get: { store.freezeThresholdF }, set: { store.freezeThresholdF = $0 })) {
                    Text(store.units == .imperial ? "32°F or below (freeze)" : "0°C or below (freeze)").tag(32)
                    Text(store.units == .imperial ? "36°F or below (frost)" : "2°C or below (frost)").tag(36)
                }
            }
            Toggle("Rain starting soon (15-minute alert)", isOn: Binding(get: { store.rainSoonAlerts }, set: { store.rainSoonAlerts = $0 }))
            Toggle("Rain alerts (notify when rain is likely soon)", isOn: Binding(get: { store.rainAlerts }, set: { store.rainAlerts = $0 }))
            Toggle("Wind alerts (notify when gusts are strong)", isOn: Binding(get: { store.windAlerts }, set: { store.windAlerts = $0 }))
            if store.windAlerts {
                let imperial = store.units == .imperial
                let shown = Binding<Double>(
                    get: { imperial ? store.windAlertMph : (store.windAlertMph * 1.609344).rounded() },
                    set: { store.windAlertMph = imperial ? $0 : $0 / 1.609344 })
                Stepper(value: shown, in: (imperial ? 15 : 25)...(imperial ? 80 : 130), step: 5) {
                    HStack { Text("Alert at gusts of"); Spacer()
                        Text("\(Int(shown.wrappedValue)) \(store.units.speedUnit)").monospacedDigit().foregroundStyle(.secondary) }
                }
            }
            Toggle("Tornado alerts (watches & warnings, US only)", isOn: Binding(get: { store.tornadoAlerts }, set: { store.tornadoAlerts = $0 }))
            Toggle("Flood alerts (watches & warnings, US only)", isOn: Binding(get: { store.floodAlerts }, set: { store.floodAlerts = $0 }))
            Toggle("Winter storm alerts (watches & warnings, US only)", isOn: Binding(get: { store.winterAlerts }, set: { store.winterAlerts = $0 }))
            Toggle("Heat alerts (advisories & warnings, US only)", isOn: Binding(get: { store.heatAlerts }, set: { store.heatAlerts = $0 }))
            Toggle("Air quality & wildfire smoke alerts", isOn: Binding(get: { store.airQualityAlerts }, set: { store.airQualityAlerts = $0 }))
            Picker("Air quality alert level", selection: Binding(get: { store.airQualityThreshold }, set: { store.airQualityThreshold = $0 })) {
                Text("Unhealthy for sensitive groups (AQI 101+)").tag(101)
                Text("Unhealthy (AQI 151+)").tag(151)
                Text("Very unhealthy (AQI 201+)").tag(201)
            }
            Toggle("UV index alerts (once a day when UV is high)", isOn: Binding(get: { store.uvAlerts }, set: { store.uvAlerts = $0 }))
            if store.uvAlerts {
                Picker("Alert when UV reaches", selection: Binding(get: { store.uvThreshold }, set: { store.uvThreshold = $0 })) {
                    Text("Moderate (3)").tag(3); Text("High (6)").tag(6)
                    Text("Very high (8)").tag(8); Text("Extreme (11)").tag(11)
                }
            }
            Toggle("Hurricane tracker (notify when a storm is near)", isOn: Binding(get: { store.hurricaneAlerts }, set: { store.hurricaneAlerts = $0 }))
            if store.hurricaneAlerts {
                let imperial = store.units == .imperial
                let shown = Binding<Double>(
                    get: { imperial ? store.hurricaneRadiusMiles : (store.hurricaneRadiusMiles * 1.609344 / 50).rounded() * 50 },
                    set: { store.hurricaneRadiusMiles = imperial ? $0 : $0 / 1.609344 })
                Stepper(value: shown, in: (imperial ? 100 : 150)...(imperial ? 1500 : 2400), step: imperial ? 100 : 150) {
                    HStack { Text("Alert when within"); Spacer()
                        Text("\(Int(shown.wrappedValue)) \(imperial ? "mi" : "km")").monospacedDigit().foregroundStyle(.secondary) }
                }
            }
            Toggle("Severe weather alerts (US only)", isOn: Binding(get: { store.severeAlerts }, set: { store.severeAlerts = $0 }))
            TestNotificationRow()
            Toggle("Launch at login", isOn: Binding(get: { store.launchAtLogin }, set: { store.launchAtLogin = $0 }))
            DressThresholdsSection()
            Section("Saved locations") {
                ForEach(store.locations) { loc in
                    HStack {
                        Text(loc.displayName)
                        Spacer()
                        if store.locations.count > 1 {
                            Button { store.remove(loc) } label: { Image(systemName: "trash") }.buttonStyle(.plain)
                        }
                    }
                }
            }
            HStack {
                Button("Done", action: done)
                Spacer()
                Button("Quit WeatherBar") { NSApplication.shared.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .frame(height: 580, alignment: .top)
    }
}


func clock(_ d: Date, _ tz: TimeZone) -> String {
    var f = Date.FormatStyle(timeZone: tz).hour().minute(); f.locale = Locale(identifier: "en_US"); return d.formatted(f)
}
func hourLabel(_ d: Date, _ tz: TimeZone) -> String {
    var f = Date.FormatStyle(timeZone: tz).hour(.defaultDigits(amPM: .abbreviated)); f.locale = Locale(identifier: "en_US"); return d.formatted(f)
}


// MARK: - Theme

enum Theme {
    static let bg = Color(red: 0.22, green: 0.23, blue: 0.28)
    static let card = Color.white.opacity(0.12)
    static let mint = Color(red: 0.45, green: 0.95, blue: 0.75)
    static let secondary = Color.white.opacity(0.72)
    static let rain = Color(red: 0.40, green: 0.78, blue: 1.0)
    static let hot = Color(red: 1.0, green: 0.62, blue: 0.30)
    static let cold = Color(red: 0.55, green: 0.80, blue: 1.0)

    static func sky(_ c: WeatherCondition, isDay: Bool) -> [Color] {
        func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r/255, green: g/255, blue: b/255) }
        if c.isSnow { return isDay ? [rgb(120,150,185), rgb(190,210,230)] : [rgb(75,88,125), rgb(130,145,180)] }
        if c.isRain || c.code >= 95 { return isDay ? [rgb(70,90,120), rgb(125,145,165)] : [rgb(52,62,95), rgb(100,115,145)] }
        if c.code == 3 || c.code == 45 || c.code == 48 { return isDay ? [rgb(95,115,140), rgb(155,170,185)] : [rgb(62,68,105), rgb(115,122,158)] }
        return isDay ? [rgb(35,120,215), rgb(120,195,245)] : [rgb(55,42,120), rgb(115,85,185)]
    }

    /// Color a temperature by how warm it is (input is converted to °F).
    static func temp(_ value: Double, _ units: Units) -> Color {
        let f = units.toFahrenheit(value)
        switch f {
        case ..<20: return Color(red: 0.60, green: 0.70, blue: 1.0)
        case ..<35: return Color(red: 0.50, green: 0.82, blue: 1.0)
        case ..<50: return Color(red: 0.45, green: 0.92, blue: 0.90)
        case ..<65: return Color(red: 0.70, green: 0.95, blue: 0.50)
        case ..<78: return Color(red: 1.0, green: 0.88, blue: 0.40)
        case ..<90: return Color(red: 1.0, green: 0.65, blue: 0.30)
        default: return Color(red: 1.0, green: 0.42, blue: 0.35)
        }
    }

    static func level(_ l: ClothingLevel) -> Color {
        switch l {
        case .tshirt: return Color(red: 1.0, green: 0.72, blue: 0.30)
        case .lightLayer: return Color(red: 0.95, green: 0.85, blue: 0.40)
        case .lightJacket: return Color(red: 0.55, green: 0.90, blue: 0.55)
        case .heavyJacket: return Color(red: 0.40, green: 0.75, blue: 1.0)
        case .winterCoat: return Color(red: 0.70, green: 0.65, blue: 1.0)
        }
    }

    static func uv(_ index: Double) -> Color {
        switch UVCategory(index: index) {
        case .low: return Color(red: 0.55, green: 0.90, blue: 0.55)
        case .moderate: return Color(red: 1.0, green: 0.88, blue: 0.40)
        case .high: return Color(red: 1.0, green: 0.65, blue: 0.30)
        case .veryHigh: return Color(red: 1.0, green: 0.42, blue: 0.35)
        case .extreme: return Color(red: 0.85, green: 0.55, blue: 1.0)
        }
    }

    static func precip(_ p: Double) -> Color {
        p >= 40 ? Color(red: 0.35, green: 0.70, blue: 1.0) : (p >= 20 ? rain : Color.white.opacity(0.5))
    }
}


// MARK: - Dress threshold editor

struct DressThresholdsSection: View {
    @EnvironmentObject var store: WeatherStore

    private var imperial: Bool { store.units == .imperial }
    private var tUnit: String { store.units.tempUnit }

    // Stored values are °F / mph; the UI shows the user's units.
    private func shownTemp(_ f: Double) -> Double { imperial ? f : ((f - 32) * 5 / 9).rounded() }
    private func storedTemp(_ v: Double) -> Double { imperial ? v : v * 9 / 5 + 32 }
    private func shownDelta(_ f: Double) -> Double { imperial ? f : (f * 5 / 9).rounded() }
    private func storedDelta(_ v: Double) -> Double { imperial ? v : v * 9 / 5 }
    private func shownWind(_ m: Double) -> Double { imperial ? m : (m * 1.609344).rounded() }
    private func storedWind(_ v: Double) -> Double { imperial ? v : v / 1.609344 }

    private func tempRow(_ title: String, _ kp: WritableKeyPath<DressAdvisor, Double>,
                         lower: Double, upper: Double) -> some View {
        let b = Binding<Double>(get: { shownTemp(store.advisor[keyPath: kp]) },
                                set: { store.advisor[keyPath: kp] = storedTemp($0) })
        return Stepper(value: b, in: shownTemp(lower)...shownTemp(upper), step: 1) {
            HStack { Text(title); Spacer(); Text("\(Int(b.wrappedValue))\(tUnit)").monospacedDigit().foregroundStyle(.secondary) }
        }
    }

    private func pctRow(_ title: String, _ kp: WritableKeyPath<DressAdvisor, Double>,
                        lower: Double, upper: Double) -> some View {
        let b = Binding<Double>(get: { store.advisor[keyPath: kp] }, set: { store.advisor[keyPath: kp] = $0 })
        return Stepper(value: b, in: lower...upper, step: 5) {
            HStack { Text(title); Spacer(); Text("\(Int(b.wrappedValue))%").monospacedDigit().foregroundStyle(.secondary) }
        }
    }

    var body: some View {
        let a = store.advisor
        Section("Feels-like bands (wear…)") {
            tempRow("T-shirt at or above", \.tshirtMin, lower: a.lightLayerMin + 1, upper: 120)
            tempRow("Light layer at or above", \.lightLayerMin, lower: a.lightJacketMin + 1, upper: a.tshirtMin - 1)
            tempRow("Light jacket at or above", \.lightJacketMin, lower: a.heavyJacketMin + 1, upper: a.lightLayerMin - 1)
            tempRow("Heavy jacket at or above", \.heavyJacketMin, lower: -40, upper: a.lightJacketMin - 1)
            Text("Below the heavy-jacket line you'll be told to wear a winter coat.")
                .font(.caption).foregroundStyle(.secondary)
        }
        Section("Extras") {
            tempRow("Hat & gloves below", \.hatGlovesBelow, lower: -40, upper: 60)
            tempRow("Sunscreen & water at or above", \.hotF, lower: 70, upper: 120)
            let spread = Binding<Double>(get: { shownDelta(store.advisor.layersSpread) },
                                         set: { store.advisor.layersSpread = storedDelta($0) })
            Stepper(value: spread, in: shownDelta(5)...shownDelta(60), step: 1) {
                HStack { Text("“Layers” when day swings"); Spacer()
                    Text("\(Int(spread.wrappedValue))\(tUnit)").monospacedDigit().foregroundStyle(.secondary) }
            }
            let wind = Binding<Double>(get: { shownWind(store.advisor.windyMph) },
                                       set: { store.advisor.windyMph = storedWind($0) })
            Stepper(value: wind, in: shownWind(5)...shownWind(60), step: 1) {
                HStack { Text("Windy at or above"); Spacer()
                    Text("\(Int(wind.wrappedValue)) \(store.units.speedUnit)").monospacedDigit().foregroundStyle(.secondary) }
            }
        }
        Section("Umbrella") {
            pctRow("Take one at or above", \.umbrellaYes, lower: a.umbrellaMaybe + 5, upper: 100)
            pctRow("Maybe at or above", \.umbrellaMaybe, lower: 0, upper: a.umbrellaYes - 5)
        }
        Button("Reset dress settings to defaults") { store.advisor = DressAdvisor() }
            .disabled(store.advisor == DressAdvisor())
    }
}


struct AlertsBanner: View {
    let alerts: [SevereAlert]
    var body: some View {
        if !alerts.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(alerts.prefix(3)) { a in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                        VStack(alignment: .leading, spacing: 1) {
                            Text(a.event).font(.system(size: 13, weight: .bold))
                            Text(a.headline).font(.caption).lineLimit(2).opacity(0.9)
                        }
                    }
                }
                if alerts.count > 3 { Text("+\(alerts.count - 3) more").font(.caption) }
            }
            .foregroundStyle(.white)
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background((alerts.first?.severity ?? .unknown) >= .severe ? Color(red: 0.78, green: 0.15, blue: 0.15) : Color(red: 0.80, green: 0.50, blue: 0.10))
        }
    }
}


/// Time-of-day picker bound to minutes after midnight.
func minutesPicker(_ title: String, _ minutes: Binding<Int>) -> some View {
    DatePicker(title, selection: Binding(
        get: { Calendar.current.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: Date()) ?? Date() },
        set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0) }),
        displayedComponents: .hourAndMinute)
}

struct TestNotificationRow: View {
    @EnvironmentObject var store: WeatherStore
    @State private var status: String?
    @State private var sending = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Button("Send test notification") {
                    sending = true
                    Task { status = await store.sendTestNotification(); sending = false }
                }.disabled(sending)
                if sending { ProgressView().controlSize(.small) }
            }
            if let status { Text(status).font(.caption).foregroundStyle(.secondary) }
        }
    }
}


struct StormBanner: View {
    let storms: [NearbyStorm]
    let units: Units
    let locationName: String
    var body: some View {
        if !storms.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(storms.prefix(2)) { n in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "hurricane")
                        Text(n.summary(locationName: locationName, units: units)).font(.caption.weight(.semibold))
                    }
                }
            }
            .foregroundStyle(.white)
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(red: 0.35, green: 0.25, blue: 0.75))
        }
    }
}


struct AirQualityBanner: View {
    let aq: AirQualitySnapshot?
    let threshold: Double
    var body: some View {
        if let aq, let alert = aq.alert(threshold: threshold) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: alert.reading.dominant == .fineParticles ? "smoke.fill" : "aqi.medium")
                VStack(alignment: .leading, spacing: 1) {
                    Text("Air quality: \(alert.reading.category.title) (AQI \(Int(alert.reading.aqi.rounded())))")
                        .font(.system(size: 13, weight: .bold))
                    Text(alert.reading.dominant.label.capitalized + (alert.startsNow ? "" : " — expected soon"))
                        .font(.caption).opacity(0.9)
                }
            }
            .foregroundStyle(.white)
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(alert.reading.category >= .unhealthy ? Color(red: 0.62, green: 0.22, blue: 0.45) : Color(red: 0.72, green: 0.45, blue: 0.12))
        }
    }
}
