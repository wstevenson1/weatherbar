# Tasks

Legend: [ ] todo, [x] done. Milestone refs in MILESTONES.md.

## M1 — Skeleton & core
- [x] T1 Create SwiftPM package (WeatherCore lib, WeatherBar exe, tests), .gitignore
- [x] T2 Models + WMO weather-code mapping (symbol + text)
- [x] T3 OpenMeteoClient: forecast fetch + decode, unit params
- [x] T4 Decoding tests with fixture JSON

## M2 — Advice
- [x] T5 DressAdvisor (levels, accessories, umbrella)
- [x] T6 DressAdvisor unit tests across bands/modifiers

## M3 — Locations
- [x] T7 Geocoder: city search via Open-Meteo
- [x] T8 ZIP lookup via Zippopotam; input classifier (ZIP vs city)
- [x] T9 Tests for input classification & geocode decoding

## M4 — UI
- [x] T10 WeatherStore (state, persistence, refresh timer, wake observer, errors)
- [x] T11 MenuBarExtra label (icon + temp)
- [x] T12 Popover: header, dress card, hourly strip, daily list
- [x] T13 Footer location menu + add-location search pane
- [x] T14 Settings pane (units, refresh, menu bar temp, launch at login)

## M5 — Packaging & verify
- [x] T15 bundle.sh producing WeatherBar.app (LSUIElement)
- [x] T16 Live smoke test against Open-Meteo (automated, passing); app launched, menu bar item shows live temp. Popover layout not yet visually verified
- [x] T17 README, commit

## M6 — Polish (done)
- [x] T18 Dark, color-coded popover; slightly lighter palette
- [x] T19 Editable dress thresholds in Settings (+ Codable/persistence tests)
- [x] T20 Rain alert notification (opt-in; fires when rain chance ≥ umbrella threshold within 3h; at most once per 6h)
- [x] T21 Severe weather alerts (US NWS): banner in popover + opt-in notification for Severe/Extreme, once per alert
- [x] T22 "Send test notification" button in Settings
- [x] T23 Menu bar unit setting (same as app / °F / °C), letter shown when it differs
- [x] T24 Wind alert notification (opt-in; gusts >= threshold within 3h; threshold editable; once per 6h)
- [x] T25 Daily morning summary notification (opt-in, time picker, rescheduled after every refresh)
- [x] T26 Weekly forecast summary notification (opt-in, weekday + time pickers; fetch 14 days, UI shows 7)
- [x] T27 Tornado alerts (NWS watches/warnings, shelter advice, 5-min alert polling) and hurricane tracker (NHC feed, radius, banner + notification on approach/upgrade)
- [x] T28 Flood alerts (NWS flood/flash flood watches, warnings, emergencies; safety advice; 5-min polling)
- [x] T29 Winter storm alerts (NWS winter storm/blizzard/ice storm/extreme cold watches & warnings; advice per type)
- [x] T30 Heat alerts (NWS heat advisories/watches/warnings incl. excessive/extreme heat; advice per level)
- [x] T31 Air quality / wildfire smoke alerts (Open-Meteo AQ, US AQI, popover banner, threshold picker)
- [x] T32 UV index alerts (hourly + daily UV from Open-Meteo, daily peak shown in header, once-a-day notification with threshold picker)
- [x] T33 Quiet hours (global hold-back with life-threatening exemption) and freeze warning (evening heads-up, freeze/frost threshold)
- [x] T34 Tomorrow preview notification (evening, default 8 PM, compares with today)
- [x] T35 15-minute rain alert (Open-Meteo minutely_15, 5-min polling, once per 90 min, respects quiet hours)
- [x] T36 Red flag / fire weather alerts (NWS Red Flag Warning, Fire Weather Watch, Fire Warning)
- [x] T37 High wind alerts (NWS High Wind/Wind Advisory/Extreme Wind) and coastal hazards (rip current, surf, small craft/gale, storm surge, tsunami)
- [x] T38 Dense fog advisories (NWS)
- [x] T39 Thunderstorm / lightning-risk alert (forecast-based, 15-minute data; not strike detection)
- [x] T40 "Also watch my other saved locations" (per-location dedup + background checks)
- [x] T41 Settings split into General / Notifications tabs with grouped sections; alert routing unified (one notification per alert)
