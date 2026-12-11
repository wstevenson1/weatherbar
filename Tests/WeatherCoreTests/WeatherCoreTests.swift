import XCTest
@testable import WeatherCore

final class DressAdvisorTests: XCTestCase {
    let a = DressAdvisor()

    func testBands() {
        XCTAssertEqual(a.advise(lowF: 78, highF: 80, rainChance: 0, windMph: 5).level, .tshirt)
        XCTAssertEqual(a.advise(lowF: 62, highF: 66, rainChance: 0, windMph: 5).level, .lightLayer)
        XCTAssertEqual(a.advise(lowF: 50, highF: 56, rainChance: 0, windMph: 5).level, .lightJacket)
        XCTAssertEqual(a.advise(lowF: 35, highF: 44, rainChance: 0, windMph: 5).level, .heavyJacket)
        XCTAssertEqual(a.advise(lowF: 10, highF: 30, rainChance: 0, windMph: 5).level, .winterCoat)
    }
    func testBoundaries() {
        XCTAssertEqual(a.advise(lowF: 75, highF: 75, rainChance: 0, windMph: 0).level, .tshirt)
        XCTAssertEqual(a.advise(lowF: 48, highF: 48, rainChance: 0, windMph: 0).level, .lightJacket)
        XCTAssertEqual(a.advise(lowF: 33, highF: 33, rainChance: 0, windMph: 0).level, .heavyJacket)
        XCTAssertEqual(a.advise(lowF: 32, highF: 32, rainChance: 0, windMph: 0).level, .winterCoat)
    }
    func testUmbrella() {
        XCTAssertEqual(a.advise(lowF: 60, highF: 60, rainChance: 40, windMph: 0).umbrella, .yes)
        XCTAssertEqual(a.advise(lowF: 60, highF: 60, rainChance: 39, windMph: 0).umbrella, .maybe)
        XCTAssertEqual(a.advise(lowF: 60, highF: 60, rainChance: 20, windMph: 0).umbrella, .maybe)
        XCTAssertEqual(a.advise(lowF: 60, highF: 60, rainChance: 19, windMph: 0).umbrella, .no)
    }
    func testModifiers() {
        XCTAssertTrue(a.advise(lowF: 35, highF: 60, rainChance: 0, windMph: 0).accessories.contains("Dress in layers"))
        XCTAssertTrue(a.advise(lowF: 40, highF: 45, rainChance: 0, windMph: 25).accessories.contains("Windbreaker or scarf"))
        XCTAssertFalse(a.advise(lowF: 70, highF: 72, rainChance: 0, windMph: 25).accessories.contains("Windbreaker or scarf"))
        XCTAssertTrue(a.advise(lowF: 20, highF: 28, rainChance: 0, windMph: 0).accessories.contains("Hat & gloves"))
        XCTAssertTrue(a.advise(lowF: 80, highF: 90, rainChance: 0, windMph: 0).accessories.contains("Sunscreen & water"))
        XCTAssertTrue(a.advise(lowF: 30, highF: 33, rainChance: 60, windMph: 0, snow: true).umbrellaText.contains("Snow"))
    }
}

final class AdvisorConfigTests: XCTestCase {
    func testCodableRoundTrip() throws {
        var a = DressAdvisor(); a.tshirtMin = 70; a.umbrellaYes = 55
        let b = try JSONDecoder().decode(DressAdvisor.self, from: JSONEncoder().encode(a))
        XCTAssertEqual(a, b)
    }
    func testCustomThresholdsChangeAdvice() {
        var a = DressAdvisor(); a.lightJacketMin = 55; a.umbrellaYes = 60
        XCTAssertEqual(a.advise(lowF: 50, highF: 54, rainChance: 50, windMph: 0).level, .heavyJacket)
        XCTAssertEqual(a.advise(lowF: 50, highF: 54, rainChance: 50, windMph: 0).umbrella, .maybe)
        XCTAssertEqual(DressAdvisor().advise(lowF: 50, highF: 54, rainChance: 50, windMph: 0).level, .lightJacket)
    }
}

final class ParsingTests: XCTestCase {
    func testClassify() {
        XCTAssertEqual(LocationQuery.classify("63043"), .zip("63043"))
        XCTAssertEqual(LocationQuery.classify(" 63043-1234 "), .zip("63043"))
        XCTAssertEqual(LocationQuery.classify("St. Louis"), .city("St. Louis"))
        XCTAssertEqual(LocationQuery.classify("6304"), .city("6304"))
    }
    func testZipParse() throws {
        let json = #"{"post code":"63043","country":"United States","places":[{"place name":"Maryland Heights","longitude":"-90.4","state":"Missouri","state abbreviation":"MO","latitude":"38.71"}]}"#
        let l = try Geocoder.parseZip(Data(json.utf8))
        XCTAssertEqual(l.first?.displayName, "Maryland Heights, MO")
        XCTAssertEqual(l.first?.latitude ?? 0, 38.71, accuracy: 0.001)
    }
    func testCityParse() throws {
        let json = #"{"results":[{"name":"Paris","latitude":48.85,"longitude":2.35,"admin1":"Île-de-France","country_code":"FR"}]}"#
        XCTAssertEqual(try Geocoder.parseCities(Data(json.utf8)).first?.displayName, "Paris, Île-de-France, FR")
        XCTAssertEqual(try Geocoder.parseCities(Data(#"{"generationtime_ms":1}"#.utf8)).count, 0)
    }
    func testForecastParse() throws {
        let json = """
        {"utc_offset_seconds":-21600,
         "current":{"temperature_2m":35,"apparent_temperature":30,"relative_humidity_2m":79,"precipitation":0,"weather_code":1,"wind_speed_10m":6,"wind_gusts_10m":10,"wind_direction_10m":315,"is_day":0},
         "hourly":{"time":["2026-12-11T08:00","2026-12-11T09:00"],"temperature_2m":[34,40],"apparent_temperature":[30,37],"precipitation_probability":[1,50],"weather_code":[0,61],"is_day":[0,1]},
         "daily":{"time":["2026-12-11"],"weather_code":[0],"temperature_2m_max":[57],"temperature_2m_min":[32],"precipitation_probability_max":[2],"wind_speed_10m_max":[10],"sunrise":["2026-12-11T07:11"],"sunset":["2026-12-11T16:41"]}}
        """
        let now = ISO8601DateFormatter().date(from: "2026-12-11T15:00:00Z")! // 09:00 local
        let s = try OpenMeteoClient.parse(Data(json.utf8), units: .imperial, now: now)
        XCTAssertEqual(s.hours.count, 2); XCTAssertEqual(s.days.count, 1)
        XCTAssertEqual(s.current.windCompass, "NW")
        XCTAssertNotNil(s.days[0].sunrise)
        XCTAssertEqual(s.calendar.component(.hour, from: s.hours[0].time), 8)
        XCTAssertEqual(s.hours[0].time.timeIntervalSince1970, ISO8601DateFormatter().date(from: "2026-12-11T14:00:00Z")!.timeIntervalSince1970)
        XCTAssertEqual(WeatherCondition(code: 61).symbol(), "cloud.rain.fill")
        // advice only has 2 waking hours -> uses them; rain 50% -> umbrella
        XCTAssertEqual(s.advice(now: now).umbrella, .yes)
    }
    func testConvert() {
        XCTAssertEqual(Units.imperial.convert(32, to: .metric), 0, accuracy: 0.001)
        XCTAssertEqual(Units.metric.convert(100, to: .imperial), 212, accuracy: 0.001)
        XCTAssertEqual(Units.imperial.convert(70, to: .imperial), 70)
    }
    func testMetricConversion() {
        XCTAssertEqual(Units.metric.toFahrenheit(0), 32, accuracy: 0.001)
        XCTAssertEqual(Units.metric.toMph(1.609344), 1, accuracy: 0.001)
    }
}

/// Hits the real network; skipped when offline.
final class LiveTests: XCTestCase {
    func testLiveZipAndForecast() async throws {
        let locs: [Location]
        do { locs = try await Geocoder().search("63043") } catch { throw XCTSkip("offline: \(error)") }
        let loc = try XCTUnwrap(locs.first)
        XCTAssertTrue(loc.displayName.contains("MO"))
        let snap = try await OpenMeteoClient().fetch(loc, units: .imperial)
        XCTAssertEqual(snap.days.count, 14)
        XCTAssertGreaterThanOrEqual(snap.hours.count, 24)
        XCTAssertTrue(snap.hours.contains { $0.windGust > 0 }, "hourly gusts should be populated")
        XCTAssertEqual(snap.days.count, 14); XCTAssertTrue(snap.days.contains { $0.uvIndexMax > 0 }, "daily UV should be populated")
        print("LIVE:", loc.displayName, snap.current.temperature, snap.current.condition.text, snap.advice())
    }
    func testLiveCity() async throws {
        let locs: [Location]
        do { locs = try await Geocoder().search("Chicago") } catch { throw XCTSkip("offline") }
        XCTAssertFalse(locs.isEmpty)
    }
}


final class RainAlertTests: XCTestCase {
    func snapshot(probs: [Double], codes: [Int]? = nil, start: Date) -> WeatherSnapshot {
        let hours = probs.enumerated().map { i, p in
            HourPoint(time: start.addingTimeInterval(Double(i) * 3600), temperature: 50, feelsLike: 50,
                      precipProbability: p, weatherCode: codes?[i] ?? 3, isDay: true)
        }
        let cur = CurrentConditions(temperature: 50, feelsLike: 50, humidity: 50, windSpeed: 5, windGust: 8,
                                    windDirection: 0, weatherCode: 3, isDay: true, precipitation: 0)
        return WeatherSnapshot(current: cur, hours: hours, days: [], units: .imperial,
                               timeZone: TimeZone(secondsFromGMT: 0)!, fetchedAt: start)
    }
    let t0 = Date(timeIntervalSince1970: 1_799_996_400)

    func testNoAlertWhenDry() {
        XCTAssertNil(snapshot(probs: [0, 10, 20, 30, 80], start: t0).rainAlert(now: t0, threshold: 40))
    }
    func testAlertWithinLookahead() {
        let a = snapshot(probs: [0, 10, 70, 30], start: t0).rainAlert(now: t0, threshold: 40)
        XCTAssertEqual(a?.probability, 70)
        XCTAssertEqual(a?.startsNow, false)
        XCTAssertEqual(a?.start, t0.addingTimeInterval(7200))
    }
    func testAlertBeyondLookaheadIgnored() {
        XCTAssertNil(snapshot(probs: [0, 0, 0, 0, 90], start: t0).rainAlert(now: t0, threshold: 40))
    }
    func testStartsNowAndSnow() {
        let a = snapshot(probs: [60, 0], codes: [73, 0], start: t0).rainAlert(now: t0.addingTimeInterval(600), threshold: 40)
        XCTAssertEqual(a?.startsNow, true); XCTAssertEqual(a?.isSnow, true)
        XCTAssertTrue(a!.body(timeZone: TimeZone(secondsFromGMT: 0)!).contains("now"))
    }
}


final class SevereAlertTests: XCTestCase {
    func testParseSortsFiltersExpired() throws {
        let json = """
        {"features":[
         {"id":"a1","properties":{"event":"Flood Watch","headline":"Flood Watch until 6PM","severity":"Moderate","expires":"2030-01-01T00:00:00-06:00"}},
         {"id":"a2","properties":{"event":"Tornado Warning","headline":"Tornado Warning for St. Louis","severity":"Extreme","ends":"2030-01-01T00:00:00-06:00"}},
         {"id":"a3","properties":{"event":"Old","headline":"Expired","severity":"Severe","expires":"2001-01-01T00:00:00-06:00"}}
        ]}
        """
        let a = try SevereAlertClient.parse(Data(json.utf8))
        XCTAssertEqual(a.map(\.id), ["a2", "a1"])
        XCTAssertEqual(a[0].severity, .extreme)
        XCTAssertTrue(a[0].severity >= .severe)
        XCTAssertEqual(try SevereAlertClient.parse(Data(#"{"features":[]}"#.utf8)).count, 0)
    }
    func testLiveNWS() async throws {
        let l = Location(name: "St. Louis", latitude: 38.627, longitude: -90.199)
        do { _ = try await SevereAlertClient().fetch(for: l) } catch { throw XCTSkip("offline/NWS: \(error)") }
        // Outside the US returns no alerts rather than an error.
        let paris = try await SevereAlertClient().fetch(for: Location(name: "Paris", latitude: 48.85, longitude: 2.35))
        XCTAssertTrue(paris.isEmpty)
    }
}


final class WindAlertTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_799_996_400)
    func snap(_ gusts: [Double], units: Units = .imperial) -> WeatherSnapshot {
        let hours = gusts.enumerated().map { i, g in
            HourPoint(time: t0.addingTimeInterval(Double(i) * 3600), temperature: 50, feelsLike: 50,
                      precipProbability: 0, weatherCode: 3, isDay: true, windGust: g)
        }
        let cur = CurrentConditions(temperature: 50, feelsLike: 50, humidity: 50, windSpeed: 5, windGust: 8,
                                    windDirection: 0, weatherCode: 3, isDay: true, precipitation: 0)
        return WeatherSnapshot(current: cur, hours: hours, days: [], units: units,
                               timeZone: TimeZone(secondsFromGMT: 0)!, fetchedAt: t0)
    }
    func testNoAlertBelowThreshold() { XCTAssertNil(snap([10, 20, 29, 15]).windAlert(now: t0, thresholdMph: 30)) }
    func testPeakAndFirstHour() {
        let a = snap([10, 32, 45, 20]).windAlert(now: t0, thresholdMph: 30)
        XCTAssertEqual(a?.gust, 45)
        XCTAssertEqual(a?.start, t0.addingTimeInterval(3600))
        XCTAssertEqual(a?.startsNow, false)
    }
    func testBeyondLookaheadIgnored() { XCTAssertNil(snap([0, 0, 0, 0, 60]).windAlert(now: t0, thresholdMph: 30)) }
    func testMetricThresholdConversion() {
        // 50 km/h ≈ 31 mph ≥ 30 mph
        XCTAssertNotNil(snap([50], units: .metric).windAlert(now: t0, thresholdMph: 30))
        XCTAssertNil(snap([40], units: .metric).windAlert(now: t0, thresholdMph: 30))
    }
    func testBody() {
        let a = snap([40]).windAlert(now: t0, thresholdMph: 30)!
        XCTAssertTrue(a.body(timeZone: TimeZone(secondsFromGMT: 0)!).contains("40 mph"))
    }
}


final class MorningSummaryTests: XCTestCase {
    // 2026-12-11 00:00 UTC; calendar tz = UTC
    let day0 = Date(timeIntervalSince1970: 1_796_947_200)

    func snap() -> WeatherSnapshot {
        let hours = (0..<48).map { i in
            HourPoint(time: day0.addingTimeInterval(Double(i) * 3600), temperature: 40, feelsLike: 40,
                      precipProbability: i == 33 ? 70 : 0, weatherCode: 3, isDay: true)
        }
        let days = [0, 1].map { d in
            DayPoint(date: day0.addingTimeInterval(Double(d) * 86400), high: 55, low: 32, precipProbability: 70,
                     weatherCode: 3, windMax: 10, sunrise: nil, sunset: nil)
        }
        let cur = CurrentConditions(temperature: 40, feelsLike: 40, humidity: 50, windSpeed: 5, windGust: 8,
                                    windDirection: 0, weatherCode: 3, isDay: true, precipitation: 0)
        return WeatherSnapshot(current: cur, hours: hours, days: days, units: .imperial,
                               timeZone: TimeZone(secondsFromGMT: 0)!, fetchedAt: day0)
    }

    func testTodaySummaryIsDry() throws {
        let s = try XCTUnwrap(snap().morningSummary(for: day0.addingTimeInterval(7.5 * 3600), locationName: "St. Louis"))
        XCTAssertEqual(s.title, "Good morning — St. Louis")
        XCTAssertTrue(s.body.contains("High 55°F, low 32°F"))
        XCTAssertTrue(s.body.contains("Wear: Heavy jacket"))
        XCTAssertTrue(s.body.contains("No umbrella needed"))
    }
    func testTomorrowSummaryUsesTomorrowsRain() throws {
        let s = try XCTUnwrap(snap().morningSummary(for: day0.addingTimeInterval((24 + 7.5) * 3600), locationName: "X"))
        XCTAssertTrue(s.body.contains("Take an umbrella"), s.body)
    }
    func testOutsideForecastReturnsNil() {
        XCTAssertNil(snap().morningSummary(for: day0.addingTimeInterval(10 * 86400), locationName: "X"))
    }
}


final class WeeklySummaryTests: XCTestCase {
    // 2026-12-11 (Friday) 00:00 UTC
    let day0 = Date(timeIntervalSince1970: 1_796_947_200)

    func snap(days n: Int = 14) -> WeatherSnapshot {
        let highs: [Double] = [50, 38, 45, 57, 52, 40, 36, 44, 46, 48, 50, 52, 54, 56]
        let lows: [Double] = [35, 28, 33, 41, 38, 30, 26, 31, 33, 35, 36, 37, 38, 39]
        let probs: [Double] = [10, 5, 70, 80, 10, 0, 0, 20, 10, 10, 10, 10, 10, 10]
        let codes: [Int] = [3, 0, 63, 61, 3, 73, 0, 3, 3, 3, 3, 3, 3, 3]
        let days = (0..<n).map { d in
            DayPoint(date: day0.addingTimeInterval(Double(d) * 86400), high: highs[d], low: lows[d],
                     precipProbability: probs[d], weatherCode: codes[d], windMax: 10, sunrise: nil, sunset: nil)
        }
        let cur = CurrentConditions(temperature: 40, feelsLike: 40, humidity: 50, windSpeed: 5, windGust: 8,
                                    windDirection: 0, weatherCode: 3, isDay: true, precipitation: 0)
        return WeatherSnapshot(current: cur, hours: [], days: days, units: .imperial,
                               timeZone: TimeZone(secondsFromGMT: 0)!, fetchedAt: day0)
    }

    func testEveningFireStartsNextDay() throws {
        // Sunday Dec 13, 6 PM → week = Mon Dec 14 … Sun Dec 20 (indices 3…9)
        let fire = day0.addingTimeInterval((2 * 24 + 18) * 3600)
        let s = try XCTUnwrap(snap().weeklySummary(firedAt: fire, locationName: "St. Louis"))
        XCTAssertEqual(s.title, "Week ahead — St. Louis")
        XCTAssertTrue(s.body.contains("Highs 36°–57°"), s.body)     // idx 3..9 → min 36 (Dec 17), max 57 (Dec 14)
        XCTAssertTrue(s.body.contains("Umbrella days: Mon."), s.body) // idx3 = Mon 80%; Sun/Tue-after not wet
        XCTAssertTrue(s.body.contains("Snow: Wed."), s.body)
        XCTAssertTrue(s.body.contains("Warmest Mon (57°)"), s.body)
        XCTAssertTrue(s.body.contains("coldest Thu (26°)"), s.body)
    }
    func testMorningFireIncludesThatDay() throws {
        let fire = day0.addingTimeInterval(8 * 3600) // Friday 8 AM → starts Fri
        let s = try XCTUnwrap(snap().weeklySummary(firedAt: fire, locationName: "X"))
        XCTAssertTrue(s.body.contains("Umbrella days: Sun, Mon."), s.body)
    }
    func testNotEnoughDaysReturnsNil() {
        XCTAssertNil(snap(days: 4).weeklySummary(firedAt: day0.addingTimeInterval(18 * 3600 + 86400 * 2), locationName: "X"))
    }
}


final class HurricaneTests: XCTestCase {
    let json = """
    {"activeStorms":[
     {"id":"al142026","binNumber":"AT4","name":"Milton","classification":"HU","intensity":"100","pressure":"950",
      "latitude":"25.0N","longitude":"84.0W","latitudeNumeric":25.0,"longitudeNumeric":-84.0,"movementDir":80,"movementSpeed":12},
     {"id":"ep052026","name":"Eugene","classification":"TS","intensity":45,"latitudeNumeric":"15.0","longitudeNumeric":"-110.0","movementDir":300,"movementSpeed":8},
     {"id":"bad","name":"NoPos","classification":"TD"}
    ]}
    """

    func testParse() throws {
        let s = try HurricaneClient.parse(Data(json.utf8))
        XCTAssertEqual(s.count, 2)               // entry without a position is dropped
        XCTAssertEqual(s[0].category, 3)         // 100 kt = Cat 3
        XCTAssertEqual(s[0].title, "Hurricane Milton")
        XCTAssertEqual(s[1].windKt, 45)          // numeric intensity + string coordinates both parse
        XCTAssertEqual(s[1].longitude, -110)
        XCTAssertNil(s[1].category)
        XCTAssertEqual(try HurricaneClient.parse(Data(#"{"activeStorms":[]}"#.utf8)).count, 0)
    }
    func testCategories() {
        func cat(_ kt: Double) -> Int? {
            TropicalStorm(id: "x", name: "X", classification: "HU", windKt: kt, latitude: 0, longitude: 0).category
        }
        XCTAssertEqual(cat(64), 1); XCTAssertEqual(cat(82), 1); XCTAssertEqual(cat(83), 2)
        XCTAssertEqual(cat(96), 3); XCTAssertEqual(cat(113), 4); XCTAssertEqual(cat(137), 5)
    }
    func testDistanceAndBearing() {
        // Miami → Havana ≈ 229 miles, bearing roughly south-southwest
        let d = Geo.distanceMiles(25.76, -80.19, 23.11, -82.37)
        XCTAssertEqual(d, 229, accuracy: 5)
        XCTAssertEqual(Compass.name(for: Geo.bearing(25.76, -80.19, 23.11, -82.37)), "SW")
    }
    func testNearbyFilterAndSummary() throws {
        let storms = try HurricaneClient.parse(Data(json.utf8))
        let tampa = Location(name: "Tampa", region: "FL", latitude: 27.95, longitude: -82.46)
        let near = HurricaneClient.nearby(storms, to: tampa, radiusMiles: 500)
        XCTAssertEqual(near.map(\.storm.name), ["Milton"])   // Eugene is thousands of miles away
        let text = near[0].summary(locationName: "Tampa", units: .imperial)
        XCTAssertTrue(text.hasPrefix("Hurricane Milton (Cat 3, 115 mph) is "), text)
        XCTAssertTrue(text.contains("of Tampa, moving E at 12 mph."), text)
        XCTAssertTrue(HurricaneClient.nearby(storms, to: tampa, radiusMiles: 50).isEmpty)
    }
    func testStageKeyChangesOnUpgrade() {
        var s = TropicalStorm(id: "al1", name: "A", classification: "HU", windKt: 70, latitude: 0, longitude: 0)
        let k1 = s.stageKey; s.windKt = 100
        XCTAssertNotEqual(k1, s.stageKey)
    }
    func testLiveFeedReachable() async throws {
        do { _ = try await HurricaneClient().fetch() } catch { throw XCTSkip("offline: \(error)") }
    }
}

final class TornadoAlertTests: XCTestCase {
    func alert(_ event: String) -> SevereAlert {
        SevereAlert(id: "x", event: event, headline: "h", severity: .severe, expires: nil)
    }
    func testClassification() {
        XCTAssertTrue(alert("Tornado Warning").isTornadoWarning)
        XCTAssertTrue(alert("Tornado Watch").isTornadoWatch)
        XCTAssertFalse(alert("Tornado Watch").isTornadoWarning)
        XCTAssertFalse(alert("Flood Warning").isTornado)
        XCTAssertTrue(alert("Tornado Warning").tornadoAdvice.hasPrefix("Take shelter now"))
        XCTAssertTrue(alert("Tornado Watch").tornadoAdvice.contains("favorable"))
    }
}


final class FloodAlertTests: XCTestCase {
    func a(_ e: String) -> SevereAlert { SevereAlert(id: "x", event: e, headline: "h", severity: .moderate, expires: nil) }
    func testNotifiable() {
        for e in ["Flood Warning", "Flood Watch", "Flash Flood Warning", "Flash Flood Watch",
                  "Coastal Flood Warning", "Flash Flood Emergency"] {
            XCTAssertTrue(a(e).isFloodNotifiable, e)
        }
        for e in ["Flood Advisory", "Flood Statement", "Tornado Warning", "Winter Storm Warning"] {
            XCTAssertFalse(a(e).isFloodNotifiable, e)
        }
    }
    func testAdvice() {
        XCTAssertTrue(a("Flash Flood Warning").floodAdvice.contains("turn around, don't drown"))
        XCTAssertTrue(a("Flash Flood Emergency").floodAdvice.hasPrefix("Move to higher ground now"))
        XCTAssertTrue(a("Flood Watch").floodAdvice.contains("possible"))
        XCTAssertTrue(a("Flash Flood Watch").floodAdvice.contains("possible"))   // a watch is never "now"
        XCTAssertTrue(a("Flood Warning").floodAdvice.contains("imminent"))
    }
}


final class WinterAlertTests: XCTestCase {
    func a(_ e: String) -> SevereAlert { SevereAlert(id: "x", event: e, headline: "h", severity: .moderate, expires: nil) }
    func testNotifiable() {
        for e in ["Winter Storm Warning", "Winter Storm Watch", "Blizzard Warning", "Ice Storm Warning",
                  "Extreme Cold Warning", "Wind Chill Warning", "Lake Effect Snow Warning", "Snow Squall Warning"] {
            XCTAssertTrue(a(e).isWinterNotifiable, e)
        }
        for e in ["Winter Weather Advisory", "Wind Chill Advisory", "Freezing Rain Advisory",
                  "Flood Warning", "Tornado Warning", "Heat Advisory"] {
            XCTAssertFalse(a(e).isWinterNotifiable, e)
        }
    }
    func testAdvice() {
        XCTAssertTrue(a("Blizzard Warning").winterAdvice.contains("Avoid travel"))
        XCTAssertTrue(a("Ice Storm Warning").winterAdvice.contains("icy"))
        XCTAssertTrue(a("Extreme Cold Warning").winterAdvice.contains("exposed skin"))
        XCTAssertTrue(a("Winter Storm Watch").winterAdvice.contains("possible"))
        XCTAssertTrue(a("Blizzard Watch").winterAdvice.contains("possible"))   // a watch is never worded as "now"
        XCTAssertTrue(a("Winter Storm Warning").winterAdvice.contains("Heavy snow"))
    }
}


final class HeatAlertTests: XCTestCase {
    func a(_ e: String) -> SevereAlert { SevereAlert(id: "x", event: e, headline: "h", severity: .moderate, expires: nil) }
    func testNotifiable() {
        for e in ["Heat Advisory", "Excessive Heat Warning", "Excessive Heat Watch", "Extreme Heat Warning", "Extreme Heat Watch"] {
            XCTAssertTrue(a(e).isHeatNotifiable, e)
        }
        for e in ["Flood Warning", "Wind Chill Advisory", "Winter Storm Warning", "Dense Fog Advisory"] {
            XCTAssertFalse(a(e).isHeatNotifiable, e)
        }
    }
    func testAdvice() {
        XCTAssertTrue(a("Heat Advisory").heatAdvice.contains("mornings and evenings"))
        XCTAssertTrue(a("Excessive Heat Warning").heatAdvice.contains("parked car"))
        XCTAssertTrue(a("Extreme Heat Watch").heatAdvice.contains("possible"))
    }
}


final class AirQualityTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_799_996_400)
    func reading(_ aqi: Double, pm25: Double = 0, pm10: Double = 0, oz: Double = 0, hour: Int = 0) -> AirQualityReading {
        AirQualityReading(time: t0.addingTimeInterval(Double(hour) * 3600), aqi: aqi, pm25Index: pm25, pm10Index: pm10, ozoneIndex: oz)
    }

    func testCategories() {
        XCTAssertEqual(AQICategory(aqi: 50), .good);       XCTAssertEqual(AQICategory(aqi: 51), .moderate)
        XCTAssertEqual(AQICategory(aqi: 100), .moderate);  XCTAssertEqual(AQICategory(aqi: 101), .unhealthyForSensitive)
        XCTAssertEqual(AQICategory(aqi: 150), .unhealthyForSensitive); XCTAssertEqual(AQICategory(aqi: 151), .unhealthy)
        XCTAssertEqual(AQICategory(aqi: 201), .veryUnhealthy); XCTAssertEqual(AQICategory(aqi: 301), .hazardous)
    }
    func testDominantPollutant() {
        XCTAssertEqual(reading(160, pm25: 160, pm10: 40, oz: 30).dominant, .fineParticles)
        XCTAssertEqual(reading(120, pm25: 60, pm10: 20, oz: 120).dominant, .ozone)
        XCTAssertEqual(reading(110, pm25: 50, pm10: 110, oz: 10).dominant, .coarseParticles)
        XCTAssertEqual(reading(10).dominant, .unknown)
    }
    func testAlertNowAndForecast() {
        let clean = AirQualitySnapshot(current: reading(40), hours: (0..<8).map { reading(40, hour: $0) })
        XCTAssertNil(clean.alert(now: t0, threshold: 101))

        let smoky = AirQualitySnapshot(current: reading(130, pm25: 130), hours: (0..<8).map { reading(130, pm25: 130, hour: $0) })
        let a = smoky.alert(now: t0, threshold: 101)
        XCTAssertEqual(a?.startsNow, true)
        XCTAssertEqual(a?.title, "Smoky air")

        // Smoke arriving at hour 3: peak is found within the 6-hour lookahead, but isn't "now".
        let coming = AirQualitySnapshot(current: reading(60),
                                        hours: (0..<8).map { reading($0 == 3 ? 170 : 60, pm25: $0 == 3 ? 170 : 60, hour: $0) })
        let c = coming.alert(now: t0, threshold: 101)
        XCTAssertEqual(c?.startsNow, false)
        XCTAssertEqual(c?.reading.category, .unhealthy)
        XCTAssertTrue(c!.body(timeZone: TimeZone(secondsFromGMT: 0)!).contains("expected around"))

        // Beyond the lookahead window is ignored.
        let far = AirQualitySnapshot(current: reading(60), hours: (0..<12).map { reading($0 == 9 ? 170 : 60, hour: $0) })
        XCTAssertNil(far.alert(now: t0, threshold: 101))
    }
    func testThresholdLevels() {
        let s = AirQualitySnapshot(current: reading(120, pm25: 120), hours: [])
        XCTAssertNotNil(s.alert(now: t0, threshold: 101))
        XCTAssertNil(s.alert(now: t0, threshold: 151))
    }
    func testParse() throws {
        let json = """
        {"utc_offset_seconds":-21600,
         "current":{"time":"2026-12-11T02:00","us_aqi":33,"us_aqi_pm2_5":33,"us_aqi_pm10":6,"us_aqi_ozone":17},
         "hourly":{"time":["2026-12-11T02:00","2026-12-11T03:00"],"us_aqi":[33,155],"us_aqi_pm2_5":[33,155],"us_aqi_pm10":[6,20],"us_aqi_ozone":[17,null]}}
        """
        let s = try AirQualityClient.parse(Data(json.utf8))
        XCTAssertEqual(s.current.aqi, 33)
        XCTAssertEqual(s.hours.count, 2)
        XCTAssertEqual(s.hours[1].category, .unhealthy)
        XCTAssertEqual(s.hours[1].ozoneIndex, 0)   // null sub-index tolerated
    }
    func testLive() async throws {
        let l = Location(name: "St. Louis", latitude: 38.627, longitude: -90.199)
        let s: AirQualitySnapshot
        do { s = try await AirQualityClient().fetch(for: l) } catch { throw XCTSkip("offline: \(error)") }
        XCTAssertGreaterThan(s.current.aqi, 0); XCTAssertFalse(s.hours.isEmpty)
    }
}


final class UVAlertTests: XCTestCase {
    // 2026-07-01 00:00 UTC, calendar tz = UTC
    let day0 = Date(timeIntervalSince1970: 1_782_864_000)
    func snap(uv: [Double]) -> WeatherSnapshot {   // 24 hourly values for one day
        let hours = uv.enumerated().map { i, v in
            HourPoint(time: day0.addingTimeInterval(Double(i) * 3600), temperature: 80, feelsLike: 80,
                      precipProbability: 0, weatherCode: 0, isDay: true, windGust: 0, uvIndex: v)
        }
        let cur = CurrentConditions(temperature: 80, feelsLike: 80, humidity: 50, windSpeed: 5, windGust: 8,
                                    windDirection: 0, weatherCode: 0, isDay: true, precipitation: 0)
        return WeatherSnapshot(current: cur, hours: hours, days: [], units: .imperial,
                               timeZone: TimeZone(secondsFromGMT: 0)!, fetchedAt: day0)
    }
    var summerDay: [Double] { (0..<24).map { h in h < 6 || h > 19 ? 0 : [1, 2, 4, 6, 8, 9, 10, 9, 8, 6, 4, 2, 1, 0][h - 6] } }

    func testCategories() {
        XCTAssertEqual(UVCategory(index: 2.9), .low);  XCTAssertEqual(UVCategory(index: 3), .moderate)
        XCTAssertEqual(UVCategory(index: 6), .high);   XCTAssertEqual(UVCategory(index: 8), .veryHigh)
        XCTAssertEqual(UVCategory(index: 11), .extreme)
    }
    func testMorningAlertFindsPeak() throws {
        let a = try XCTUnwrap(snap(uv: summerDay).uvAlert(now: day0.addingTimeInterval(8 * 3600), threshold: 6))
        XCTAssertEqual(a.peak, 10)
        XCTAssertEqual(a.peakTime, day0.addingTimeInterval(12 * 3600))
        XCTAssertEqual(a.category, .veryHigh)
        let body = a.body(timeZone: TimeZone(secondsFromGMT: 0)!).replacingOccurrences(of: "\u{202F}", with: " ")
        XCTAssertTrue(body.contains("peaks at 10 (Very High) around 12 PM"), body)
    }
    func testNoAlertAfterPeakHasPassed() {
        XCTAssertNil(snap(uv: summerDay).uvAlert(now: day0.addingTimeInterval(17 * 3600), threshold: 6))
    }
    func testThresholdAndWinterDay() {
        XCTAssertNil(snap(uv: summerDay).uvAlert(now: day0.addingTimeInterval(8 * 3600), threshold: 11))
        XCTAssertNil(snap(uv: (0..<24).map { _ in 1 }).uvAlert(now: day0, threshold: 3))
    }
    func testDayKeyAndParse() throws {
        XCTAssertEqual(snap(uv: []).dayKey(for: day0.addingTimeInterval(5 * 3600)), "2026-07-01")
        let json = """
        {"utc_offset_seconds":0,
         "current":{"temperature_2m":80,"apparent_temperature":80,"relative_humidity_2m":50,"precipitation":0,"weather_code":0,"wind_speed_10m":5,"wind_gusts_10m":8,"wind_direction_10m":0,"is_day":1},
         "hourly":{"time":["2026-07-01T12:00"],"temperature_2m":[80],"apparent_temperature":[80],"precipitation_probability":[0],"weather_code":[0],"is_day":[1],"wind_gusts_10m":[8],"uv_index":[9.5]},
         "daily":{"time":["2026-07-01"],"weather_code":[0],"temperature_2m_max":[85],"temperature_2m_min":[65],"precipitation_probability_max":[0],"wind_speed_10m_max":[8],"sunrise":["2026-07-01T05:30"],"sunset":["2026-07-01T20:30"],"uv_index_max":[9.5]}}
        """
        let s = try OpenMeteoClient.parse(Data(json.utf8), units: .imperial)
        XCTAssertEqual(s.hours[0].uvIndex, 9.5); XCTAssertEqual(s.days[0].uvIndexMax, 9.5)
    }
}


final class QuietHoursTests: XCTestCase {
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!; return c }
    func at(_ h: Int, _ m: Int = 0) -> Date { Date(timeIntervalSince1970: 1_796_947_200 + Double(h * 3600 + m * 60)) }

    func testOvernightWindow() {
        let q = QuietHours(enabled: true, startMinutes: 22 * 60, endMinutes: 7 * 60)
        XCTAssertTrue(q.contains(at(22), calendar: cal));  XCTAssertTrue(q.contains(at(23, 59), calendar: cal))
        XCTAssertTrue(q.contains(at(0), calendar: cal));   XCTAssertTrue(q.contains(at(6, 59), calendar: cal))
        XCTAssertFalse(q.contains(at(7), calendar: cal));  XCTAssertFalse(q.contains(at(12), calendar: cal))
        XCTAssertFalse(q.contains(at(21, 59), calendar: cal))
    }
    func testSameDayWindowAndDisabled() {
        let q = QuietHours(enabled: true, startMinutes: 13 * 60, endMinutes: 15 * 60)
        XCTAssertTrue(q.contains(at(14), calendar: cal)); XCTAssertFalse(q.contains(at(15), calendar: cal))
        XCTAssertFalse(QuietHours(enabled: false).contains(at(23), calendar: cal))
        XCTAssertFalse(QuietHours(enabled: true, startMinutes: 60, endMinutes: 60).contains(at(1), calendar: cal))
    }
    func testUrgentClassification() {
        func a(_ e: String) -> SevereAlert { SevereAlert(id: "x", event: e, headline: "h", severity: .severe, expires: nil) }
        for e in ["Tornado Warning", "Tornado Emergency", "Flash Flood Warning", "Flash Flood Emergency"] {
            XCTAssertTrue(a(e).isLifeThreatening, e)
        }
        for e in ["Tornado Watch", "Flash Flood Watch", "Flood Warning", "Severe Thunderstorm Warning",
                  "Winter Storm Warning", "Excessive Heat Warning"] {
            XCTAssertFalse(a(e).isLifeThreatening, e)
        }
    }
}

final class FreezeAlertTests: XCTestCase {
    let day0 = Date(timeIntervalSince1970: 1_796_947_200)   // 2026-12-11 00:00 UTC
    func snap(temps: [Double], units: Units = .imperial) -> WeatherSnapshot {
        let hours = temps.enumerated().map { i, t in
            HourPoint(time: day0.addingTimeInterval(Double(i) * 3600), temperature: t, feelsLike: t,
                      precipProbability: 0, weatherCode: 0, isDay: true)
        }
        let cur = CurrentConditions(temperature: 40, feelsLike: 40, humidity: 50, windSpeed: 5, windGust: 8,
                                    windDirection: 0, weatherCode: 0, isDay: true, precipitation: 0)
        return WeatherSnapshot(current: cur, hours: hours, days: [], units: units,
                               timeZone: TimeZone(secondsFromGMT: 0)!, fetchedAt: day0)
    }
    /// 48 hours: warm by day, `nightLow` at 5 AM tomorrow (hour 29).
    func temps(nightLow: Double) -> [Double] { (0..<48).map { $0 == 29 ? nightLow : 45 } }

    func testFreezeTonight() throws {
        let a = try XCTUnwrap(snap(temps: temps(nightLow: 28)).freezeAlert(now: day0.addingTimeInterval(18 * 3600)))
        XCTAssertEqual(a.low, 28); XCTAssertTrue(a.isFreeze)
        XCTAssertEqual(a.lowTime, day0.addingTimeInterval(29 * 3600))
        XCTAssertEqual(a.title, "Freeze tonight")
        let body = a.body(timeZone: TimeZone(secondsFromGMT: 0)!).replacingOccurrences(of: "\u{202F}", with: " ")
        XCTAssertTrue(body.contains("Overnight low of 28°F around 5 AM"), body)
    }
    func testFrostNeedsHigherThreshold() throws {
        let s = snap(temps: temps(nightLow: 35))
        let now = day0.addingTimeInterval(18 * 3600)
        XCTAssertNil(s.freezeAlert(now: now, thresholdF: 32))
        let a = try XCTUnwrap(s.freezeAlert(now: now, thresholdF: 36))
        XCTAssertFalse(a.isFreeze); XCTAssertEqual(a.title, "Frost tonight")
    }
    func testOnlyEveningAndWindowEnd() {
        let s = snap(temps: temps(nightLow: 20))
        XCTAssertNil(s.freezeAlert(now: day0.addingTimeInterval(10 * 3600)))            // morning: not an evening heads-up
        // A freeze after 9 AM tomorrow is outside tonight's window.
        let late = snap(temps: (0..<48).map { $0 == 34 ? 20 : 45 })
        XCTAssertNil(late.freezeAlert(now: day0.addingTimeInterval(18 * 3600)))
    }
    func testMetricThreshold() throws {
        // -1°C ≈ 30°F → freeze
        let a = try XCTUnwrap(snap(temps: temps(nightLow: -1), units: .metric).freezeAlert(now: day0.addingTimeInterval(18 * 3600)))
        XCTAssertTrue(a.isFreeze)
        XCTAssertTrue(a.body(timeZone: TimeZone(secondsFromGMT: 0)!).contains("-1°C"))
    }
}


final class TomorrowPreviewTests: XCTestCase {
    let day0 = Date(timeIntervalSince1970: 1_796_947_200)   // 2026-12-11 00:00 UTC
    func snap(todayHigh: Double, tomorrowHigh: Double, tomorrowRain: Double = 0, includeTomorrow: Bool = true) -> WeatherSnapshot {
        let hours = (0..<48).map { i in
            let tomorrow = i >= 24
            return HourPoint(time: day0.addingTimeInterval(Double(i) * 3600),
                             temperature: tomorrow ? tomorrowHigh - 10 : todayHigh - 10,
                             feelsLike: tomorrow ? tomorrowHigh - 10 : todayHigh - 10,
                             precipProbability: tomorrow && i == 33 ? tomorrowRain : 0, weatherCode: 3, isDay: true)
        }
        var days = [DayPoint(date: day0, high: todayHigh, low: todayHigh - 20, precipProbability: 0,
                             weatherCode: 3, windMax: 5, sunrise: nil, sunset: nil)]
        if includeTomorrow {
            days.append(DayPoint(date: day0.addingTimeInterval(86400), high: tomorrowHigh, low: tomorrowHigh - 20,
                                 precipProbability: tomorrowRain, weatherCode: tomorrowRain >= 40 ? 63 : 3,
                                 windMax: 5, sunrise: nil, sunset: nil))
        }
        let cur = CurrentConditions(temperature: 40, feelsLike: 40, humidity: 50, windSpeed: 5, windGust: 8,
                                    windDirection: 0, weatherCode: 3, isDay: true, precipitation: 0)
        return WeatherSnapshot(current: cur, hours: hours, days: days, units: .imperial,
                               timeZone: TimeZone(secondsFromGMT: 0)!, fetchedAt: day0)
    }
    let eight = 20.0 * 3600

    func testColderAndRainy() throws {
        let p = try XCTUnwrap(snap(todayHigh: 60, tomorrowHigh: 45, tomorrowRain: 70)
            .tomorrowPreview(firedAt: day0.addingTimeInterval(eight), locationName: "St. Louis"))
        XCTAssertEqual(p.title, "Tomorrow in St. Louis")
        XCTAssertTrue(p.body.hasPrefix("Rain. High 45°F (15° colder than today), low 25°F."), p.body)
        XCTAssertTrue(p.body.contains("Take an umbrella"), p.body)
        XCTAssertTrue(p.body.contains("Wear:"), p.body)
    }
    func testWarmerAndSmallChangeOmitted() throws {
        let warm = try XCTUnwrap(snap(todayHigh: 50, tomorrowHigh: 62).tomorrowPreview(firedAt: day0.addingTimeInterval(eight), locationName: "X"))
        XCTAssertTrue(warm.body.contains("(12° warmer than today)"), warm.body)
        let same = try XCTUnwrap(snap(todayHigh: 50, tomorrowHigh: 53).tomorrowPreview(firedAt: day0.addingTimeInterval(eight), locationName: "X"))
        XCTAssertFalse(same.body.contains("than today"), same.body)
        XCTAssertTrue(same.body.contains("No umbrella needed"), same.body)
    }
    func testMissingTomorrowReturnsNil() {
        XCTAssertNil(snap(todayHigh: 50, tomorrowHigh: 50, includeTomorrow: false)
            .tomorrowPreview(firedAt: day0.addingTimeInterval(eight), locationName: "X"))
    }
}


final class RainNowcastTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_796_976_000)   // 2026-12-11 08:00 UTC
    func slot(_ minutesAfter: Int, _ mm: Double, code: Int = 61) -> NowcastSlot {
        NowcastSlot(time: t0.addingTimeInterval(Double(minutesAfter) * 60), precipMm: mm, weatherCode: code)
    }

    func testRainStartingSoon() throws {
        // Dry now; the slot ending at +30 min (covering +15…+30) is wet → starts in ~15 minutes.
        let n = Nowcast(currentMm: 0, slots: [slot(0, 0), slot(15, 0), slot(30, 0.6), slot(45, 1.0)])
        let a = try XCTUnwrap(n.alert(now: t0))
        XCTAssertEqual(a.minutes, 15)
        XCTAssertEqual(a.intensity, .moderate)
        XCTAssertEqual(a.body, "Rain starting in about 15 minutes (moderate) — grab an umbrella.")
        XCTAssertFalse(a.isSnow)
    }
    func testStartingNow() throws {
        let a = try XCTUnwrap(Nowcast(currentMm: 0, slots: [slot(15, 0.2)]).alert(now: t0))
        XCTAssertEqual(a.minutes, 0)
        XCTAssertTrue(a.body.contains("starting now (light)"), a.body)
    }
    func testAlreadyRainingOrBeyondWindowOrTooLight() {
        XCTAssertNil(Nowcast(currentMm: 0.4, slots: [slot(15, 0.6)]).alert(now: t0))          // already raining
        XCTAssertNil(Nowcast(currentMm: 0, slots: [slot(45, 2.0)]).alert(now: t0))            // too far ahead
        XCTAssertNil(Nowcast(currentMm: 0, slots: [slot(15, 0.05)]).alert(now: t0))           // below threshold
        XCTAssertNil(Nowcast(currentMm: 0, slots: [slot(-15, 3.0)]).alert(now: t0))           // in the past
    }
    func testSnowAndHeavy() throws {
        let a = try XCTUnwrap(Nowcast(currentMm: 0, slots: [slot(30, 2.5, code: 73)]).alert(now: t0))
        XCTAssertTrue(a.isSnow); XCTAssertEqual(a.intensity, .heavy)
        XCTAssertEqual(a.title, "Snow starting soon")
        XCTAssertTrue(a.body.contains("bring a hood"))
    }
    func testParse() throws {
        let json = """
        {"utc_offset_seconds":0,"current":{"time":"2026-12-11T08:00","precipitation":0.0},
         "minutely_15":{"time":["2026-12-11T08:00","2026-12-11T08:15"],"precipitation":[0.0,null],"weather_code":[3,61]}}
        """
        let n = try NowcastClient.parse(Data(json.utf8))
        XCTAssertEqual(n.slots.count, 2); XCTAssertEqual(n.slots[1].precipMm, 0)   // null tolerated
        XCTAssertEqual(n.slots[0].time, t0)
    }
    func testLive() async throws {
        let l = Location(name: "St. Louis", latitude: 38.627, longitude: -90.199)
        let n: Nowcast
        do { n = try await NowcastClient().fetch(for: l) } catch { throw XCTSkip("offline: \(error)") }
        XCTAssertFalse(n.slots.isEmpty)
    }
}

final class NewAlertCategoryTests: XCTestCase {
    func a(_ e: String, _ sev: AlertSeverity = .moderate) -> SevereAlert {
        SevereAlert(id: "x", event: e, headline: "HEAD", severity: sev, expires: nil)
    }

    func testFireWeather() {
        for e in ["Red Flag Warning", "Fire Weather Watch", "Fire Warning"] { XCTAssertTrue(a(e).isFireWeather, e) }
        XCTAssertFalse(a("Flood Warning").isFireWeather)
        XCTAssertTrue(a("Red Flag Warning").fireAdvice.contains("No outdoor burning"))
        XCTAssertTrue(a("Fire Weather Watch").fireAdvice.contains("may develop"))
        XCTAssertTrue(a("Fire Warning").fireAdvice.contains("evacuation"))
        XCTAssertTrue(a("Fire Warning").isLifeThreatening)
        XCTAssertFalse(a("Red Flag Warning").isLifeThreatening)
    }
    func testHighWind() {
        for e in ["High Wind Warning", "High Wind Watch", "Wind Advisory", "Lake Wind Advisory", "Extreme Wind Warning"] {
            XCTAssertTrue(a(e).isWindNotifiable, e)
        }
        for e in ["Wind Chill Advisory", "Wind Chill Warning", "Hurricane Force Wind Warning", "Flood Warning"] {
            XCTAssertFalse(a(e).isWindNotifiable, e)
        }
        XCTAssertTrue(a("Extreme Wind Warning").isLifeThreatening)
        XCTAssertTrue(a("Wind Advisory").windAdvice.contains("Gusty"))
        XCTAssertTrue(a("High Wind Warning").windAdvice.contains("Damaging"))
    }
    func testCoastal() {
        for e in ["Rip Current Statement", "High Surf Advisory", "Beach Hazards Statement", "Small Craft Advisory",
                  "Gale Warning", "Storm Warning", "Hazardous Seas Warning", "Storm Surge Warning",
                  "Tsunami Warning", "Hurricane Force Wind Warning"] {
            XCTAssertTrue(a(e).isCoastalHazard, e)
        }
        // "Winter Storm Warning" must not be mistaken for the marine "Storm Warning"; coastal flooding is a flood alert.
        for e in ["Winter Storm Warning", "Coastal Flood Warning", "Flood Watch", "Tornado Warning"] {
            XCTAssertFalse(a(e).isCoastalHazard, e)
        }
        XCTAssertTrue(a("Tsunami Warning").isLifeThreatening); XCTAssertTrue(a("Storm Surge Warning").isLifeThreatening)
        XCTAssertFalse(a("Rip Current Statement").isLifeThreatening)
        XCTAssertTrue(a("Rip Current Statement").coastalAdvice.contains("swim parallel"))
        XCTAssertTrue(a("Tsunami Warning").coastalAdvice.contains("high ground"))
    }
    func testFog() {
        for e in ["Dense Fog Advisory", "Freezing Fog Advisory"] { XCTAssertTrue(a(e).isFog, e) }
        XCTAssertFalse(a("Wind Advisory").isFog)
        XCTAssertTrue(a("Dense Fog Advisory").fogAdvice.contains("low-beam"))
    }

    // MARK: routing

    func testRoutePicksFirstEnabledCategory() throws {
        let r = try XCTUnwrap(a("Tornado Warning", .extreme).route(enabled: [.tornado, .wind], severeEnabled: true))
        XCTAssertEqual(r.emoji, "🌪️")
        XCTAssertTrue(r.body.hasPrefix("HEAD\nTake shelter now"))
    }
    func testRouteFallsBackToSevereOnlyWhenNoDedicatedCategoryEnabled() throws {
        // Tornado category is off, so a Severe tornado alert is announced generically.
        let r = try XCTUnwrap(a("Tornado Watch", .severe).route(enabled: [.flood], severeEnabled: true))
        XCTAssertEqual(r.emoji, "⚠️"); XCTAssertEqual(r.body, "HEAD")
        XCTAssertNil(a("Tornado Watch", .severe).route(enabled: [.flood], severeEnabled: false))
        XCTAssertNil(a("Wind Advisory", .minor).route(enabled: [], severeEnabled: true))   // below Severe
    }
    func testRouteNoDoubleNotificationAndPriority() throws {
        // A fire alert that is also Severe is announced once, by its dedicated category.
        let r = try XCTUnwrap(a("Red Flag Warning", .severe).route(enabled: [.fire], severeEnabled: true))
        XCTAssertEqual(r.emoji, "🔥")
        // Wind advisory when only fog is enabled → nothing.
        XCTAssertNil(a("Wind Advisory").route(enabled: [.fog], severeEnabled: false))
        XCTAssertEqual(try XCTUnwrap(a("Dense Fog Advisory").route(enabled: [.fog], severeEnabled: false)).emoji, "🌫️")
        XCTAssertEqual(try XCTUnwrap(a("High Surf Advisory").route(enabled: [.coastal], severeEnabled: false)).emoji, "🏖️")
        XCTAssertEqual(try XCTUnwrap(a("High Wind Warning").route(enabled: [.wind], severeEnabled: false)).emoji, "💨")
    }
}

final class ThunderAlertTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_796_976_000)
    func slot(_ m: Int, code: Int) -> NowcastSlot { NowcastSlot(time: t0.addingTimeInterval(Double(m) * 60), precipMm: 0, weatherCode: code) }

    func testThunderNow() throws {
        let t = try XCTUnwrap(Nowcast(currentMm: 1, slots: [], currentCode: 95).thunderAlert(now: t0))
        XCTAssertEqual(t.minutes, 0)
        XCTAssertTrue(t.body.contains("right now"))
        XCTAssertTrue(t.body.contains("you're close enough to be struck"))
    }
    func testThunderComing() throws {
        let t = try XCTUnwrap(Nowcast(currentMm: 0, slots: [slot(15, code: 3), slot(45, code: 96)], currentCode: 3).thunderAlert(now: t0))
        XCTAssertEqual(t.minutes, 30)      // slot ends at +45, covers +30…+45
        XCTAssertTrue(t.body.contains("within about 30 minutes"))
    }
    func testNoThunder() {
        XCTAssertNil(Nowcast(currentMm: 0, slots: [slot(15, code: 61), slot(30, code: 63)], currentCode: 61).thunderAlert(now: t0))
        XCTAssertNil(Nowcast(currentMm: 0, slots: [slot(90, code: 95)], currentCode: 3).thunderAlert(now: t0))   // beyond window
        XCTAssertNil(Nowcast(currentMm: 0, slots: [slot(-15, code: 95)], currentCode: 3).thunderAlert(now: t0)) // past
    }
    func testParseCurrentCode() throws {
        let json = """
        {"utc_offset_seconds":0,"current":{"time":"2026-12-11T08:00","precipitation":0.0,"weather_code":95},
         "minutely_15":{"time":["2026-12-11T08:00"],"precipitation":[0.0],"weather_code":[95]}}
        """
        XCTAssertEqual(try NowcastClient.parse(Data(json.utf8)).currentCode, 95)
    }
}
