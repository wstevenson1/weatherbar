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
        .frame(width: 340)
        .onAppear { Task { await store.refresh() } }
    }
}

struct WeatherPane: View {
    @EnvironmentObject var store: WeatherStore

    var body: some View {
        ScrollView {
            if let s = store.snapshot {
                VStack(alignment: .leading, spacing: 14) {
                    HeaderView(snap: s)
                    DressCard(advice: s.advice())
                    HourlyStrip(snap: s)
                    DailyList(snap: s)
                    if let e = store.errorMessage {
                        Label("\(e) — showing last update", systemImage: "wifi.slash")
                            .font(.caption).foregroundStyle(.orange)
                    }
                    Text("Updated \(s.fetchedAt.formatted(date: .omitted, time: .shortened)) · Open-Meteo")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(14)
            } else {
                VStack(spacing: 10) {
                    if let e = store.errorMessage {
                        Image(systemName: "exclamationmark.triangle").font(.largeTitle)
                        Text(e).multilineTextAlignment(.center)
                        Button("Retry") { Task { await store.refresh() } }
                    } else { ProgressView(); Text("Loading weather…").foregroundStyle(.secondary) }
                }
                .frame(maxWidth: .infinity, minHeight: 240)
            }
        }
        .frame(height: 560)
    }
}

struct HeaderView: View {
    let snap: WeatherSnapshot
    var body: some View {
        let c = snap.current
        VStack(spacing: 8) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: c.condition.symbol(isDay: c.isDay))
                    .font(.system(size: 34)).symbolRenderingMode(.multicolor).frame(width: 44)
                Text("\(Int(c.temperature.rounded()))°").font(.system(size: 64, weight: .light))
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    stat("FEELS LIKE", "\(Int(c.feelsLike.rounded()))°")
                    stat("PRECIP", "\(Int((snap.days.first?.precipProbability ?? 0).rounded()))%")
                    stat("WIND", "\(Int(c.windSpeed.rounded())) (\(Int(c.windGust.rounded()))) \(c.windCompass)")
                    stat("HUMIDITY", "\(Int(c.humidity.rounded()))%")
                }.font(.caption)
            }
            Text(c.condition.text + (c.isDay ? " today" : " tonight")).font(.headline)
            if let d = snap.days.first, let sr = d.sunrise, let ss = d.sunset {
                Text("↑ \(clock(sr, snap.timeZone)) · ↓ \(clock(ss, snap.timeZone)) · \(Int(d.high.rounded()))°↑ \(Int(d.low.rounded()))°↓")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
    func stat(_ k: String, _ v: String) -> some View {
        HStack(spacing: 4) { Text(k).foregroundStyle(.secondary); Text(v).bold() }
    }
}

struct DressCard: View {
    let advice: DressAdvice
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: advice.level.symbol).font(.title2).foregroundStyle(.tint).frame(width: 30)
                VStack(alignment: .leading) {
                    Text("Wear: \(advice.level.title)").font(.headline)
                    Text(advice.reason).font(.caption).foregroundStyle(.secondary)
                }
            }
            if !advice.accessories.isEmpty {
                Text(advice.accessories.joined(separator: " · ")).font(.caption)
            }
            HStack {
                Image(systemName: advice.umbrella.symbol)
                    .foregroundStyle(advice.umbrella == .no ? Color.secondary : Color.blue).frame(width: 30)
                Text(advice.umbrellaText).font(.callout)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct HourlyStrip: View {
    let snap: WeatherSnapshot
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(snap.upcomingHours()) { h in
                    VStack(spacing: 4) {
                        Text(hourLabel(h.time, snap.timeZone))
                            .font(.caption2).foregroundStyle(.secondary)
                        Image(systemName: h.condition.symbol(isDay: h.isDay)).symbolRenderingMode(.multicolor)
                        Text("\(Int(h.temperature.rounded()))°").font(.callout.monospacedDigit())
                        Text(h.precipProbability >= 10 ? "\(Int(h.precipProbability))%" : " ")
                            .font(.caption2).foregroundStyle(.blue)
                    }
                }
            }
        }
    }
}

struct DailyList: View {
    let snap: WeatherSnapshot
    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(snap.days.enumerated()), id: \.element.id) { i, d in
                HStack {
                    Image(systemName: d.condition.symbol()).symbolRenderingMode(.multicolor).frame(width: 28)
                    Text(i == 0 ? "Today" : weekday(d.date)).lineLimit(1).minimumScaleFactor(0.8).frame(width: 84, alignment: .leading)
                    Text(d.condition.text).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Spacer()
                    Text("\(Int(d.high.rounded()))↑ \(Int(d.low.rounded()))↓").monospacedDigit()
                    Text("\(Int(d.precipProbability))%").font(.caption).foregroundStyle(.blue).frame(width: 34, alignment: .trailing)
                }
            }
        }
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
        .padding(14).frame(height: 560, alignment: .top)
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
            Toggle("Show temperature in menu bar", isOn: Binding(get: { store.showMenuBarTemp }, set: { store.showMenuBarTemp = $0 }))
            Toggle("Launch at login", isOn: Binding(get: { store.launchAtLogin }, set: { store.launchAtLogin = $0 }))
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
        .frame(height: 560, alignment: .top)
    }
}


func clock(_ d: Date, _ tz: TimeZone) -> String {
    var f = Date.FormatStyle(timeZone: tz).hour().minute(); f.locale = Locale(identifier: "en_US"); return d.formatted(f)
}
func hourLabel(_ d: Date, _ tz: TimeZone) -> String {
    var f = Date.FormatStyle(timeZone: tz).hour(.defaultDigits(amPM: .abbreviated)); f.locale = Locale(identifier: "en_US"); return d.formatted(f)
}
