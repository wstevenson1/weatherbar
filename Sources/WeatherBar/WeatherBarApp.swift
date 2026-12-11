import SwiftUI
import WeatherCore

@main
struct WeatherBarApp: App {
    @StateObject private var store = WeatherStore()

    var body: some Scene {
        MenuBarExtra {
            PopoverView().environmentObject(store)
        } label: {
            let symbol = store.snapshot.map { $0.current.condition.symbol(isDay: $0.current.isDay) } ?? "cloud.sun"
            HStack(spacing: 3) {
                Image(systemName: symbol)
                if !store.menuBarTitle.isEmpty { Text(store.menuBarTitle) }
            }
            .help(store.tooltip)
        }
        .menuBarExtraStyle(.window)
    }
}
