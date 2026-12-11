# WeatherBar — Specification

A native macOS menu bar weather app (Swift/SwiftUI), inspired by Carrot Weather's menu bar popover.
Answers two questions at a glance: **"What's the weather today?"** and **"How do I dress / do I need an umbrella?"**

## Goals
1. Live in the menu bar showing an icon + current temperature; click opens a popover.
2. Show today's weather: current temp, feels-like, precip chance, wind (with gusts), humidity, sunrise/sunset, condition summary.
3. Hourly strip (next 24h) and 7-day forecast (hi/lo, precip %, condition).
4. **Dress & umbrella advice** for the day, derived from forecast data.
5. Choose location by **city name or US ZIP code**; save multiple locations and switch between them.
6. Free data source, no API key.

## Non-goals (v1)
Government severe-weather alerts, radar maps, Wi-Fi/CoreLocation auto-location, widgets, App Store distribution, animated Carrot-style scenery.

## Data sources
- **Open-Meteo Forecast API** (`api.open-meteo.com/v1/forecast`) — free, keyless. Current, hourly, daily.
- **Open-Meteo Geocoding API** (`geocoding-api.open-meteo.com/v1/search`) — city search.
- **Zippopotam.us** (`api.zippopotam.us/us/<zip>`) — free, keyless; resolves 5-digit US ZIP to lat/lon.
- Requests are made in the user's chosen units (°F/mph or °C/km/h); refetched when units change.

## Functional requirements
| ID | Requirement |
|----|-------------|
| F1 | Menu bar item shows weather SF Symbol + rounded temperature (toggle in settings). |
| F2 | Popover header: big temp, feels-like, precip %, wind speed (gust) + direction, condition text. |
| F3 | Dress card: clothing level, accessories, umbrella yes/no/maybe, one-line reason. |
| F4 | Hourly strip: next 24 hours with symbol, temp, precip %. |
| F5 | Daily list: 7 days, symbol, weekday, hi/lo, precip %. |
| F6 | Location picker menu at bottom; add location by typing city or 5-digit ZIP; remove saved locations. |
| F7 | Settings: units, refresh interval (15/30/60 min), menu bar temp on/off, launch at login. |
| F8 | Auto-refresh on interval and on wake; manual refresh; show last-updated and error states (offline) while keeping stale data. |
| F9 | Selected/saved locations and settings persist across launches. |
| F10 | App is menu-bar only (no Dock icon). |

## Dress advice logic (defaults, °F-equivalent, "feels-like" for 7am–10pm today)
Let `lo`/`hi` = min/max feels-like in that window, `mid = (lo+hi)/2`.

| mid feels-like | Level |
|---|---|
| ≥ 75 | T-shirt weather |
| 62–74 | Light layer (long sleeves) |
| 48–61 | Light jacket |
| 33–47 | Heavy jacket |
| < 33 | Winter coat + hat & gloves |

Modifiers: spread `hi-lo ≥ 20` → "dress in layers"; wind ≥ 20 mph and mid < 60 → "windbreaker/scarf"; `lo < 25` → add hat & gloves; `hi ≥ 85` → "sunscreen/hydrate" hint.
Umbrella: max precip probability in window ≥ 40% → **Take an umbrella**; 20–39% → **Maybe — pack a compact one**; < 20% → **No umbrella**. Snow codes say "snow — hood/boots" instead of umbrella wording.
All thresholds are user-editable in Settings (steppers shown in the chosen units, ordering enforced so bands cannot overlap, reset-to-defaults button) and persisted in UserDefaults.

## Architecture
- Swift Package, macOS 14+, SwiftUI `MenuBarExtra(.window)`, `LSUIElement`.
- `WeatherCore` (library, unit-tested): models, `OpenMeteoClient`, `Geocoder`, `DressAdvisor`, `WMOCondition`.
- `WeatherBar` (executable): `WeatherStore` (ObservableObject, persistence, refresh), SwiftUI views.
- `scripts/bundle.sh` assembles `WeatherBar.app` with Info.plist from the release build.

## Acceptance
- `swift build` and `swift test` pass; app launches, shows live data for a searched city and ZIP, advice matches table above for fixture inputs, relaunch restores state.

## Rain alerts
Opt-in toggle in Settings. After each refresh, if any of the next 3 hours has precipitation chance ≥ the "take an umbrella" threshold, a notification is posted (max one per 6 hours).

## Severe weather alerts
US only, via api.weather.gov (free, no key). Active alerts for the selected location show as a banner in the popover. With the opt-in toggle on, a notification is posted once per new Severe/Extreme alert. Non-US locations return no alerts.

## Wind alerts
Opt-in toggle in Settings with an editable gust threshold (default 30 mph). After each refresh, if any of the next 3 hours has forecast gusts at or above the threshold, a notification is posted (max one per 6 hours).

## Morning summary
Opt-in daily notification at a user-chosen time (default 7:30 AM): conditions, high/low, what to wear, umbrella advice. Scheduled as a local calendar notification and rebuilt from the latest forecast after every refresh, so it still delivers if the app is asleep; text is at most one refresh interval old.

## Weekly summary
Opt-in notification on a chosen weekday/time (default Sunday 6 PM): temperature ranges, umbrella days, snow days, warmest/coldest day for the next 7 days. Same scheduling model as the morning summary. The forecast is now fetched for 14 days (so a summary several days out still has a full week); the popover shows 7.

## Tornado alerts
Opt-in. Notifies once for each NWS Tornado Watch/Warning at the selected US location with plain shelter advice. Alerts are polled every 5 minutes while tornado or severe alerts are enabled (the forecast refresh stays at the chosen interval).

## Hurricane tracker
Opt-in. Reads the National Hurricane Center active-storms feed (Atlantic + East/Central Pacific). Storms within a configurable radius (default 500 mi) appear as a popover banner; with the toggle on, a notification fires when a storm first enters the radius and again when it strengthens (e.g. tropical storm to hurricane, or to a higher category). The feed is empty out of season.

## Flood alerts
Opt-in. Notifies once for each NWS flood or flash flood watch, warning or emergency (including coastal/lakeshore flood) at the selected US location, with safety advice ("turn around, don't drown"). Advisories and statements appear in the popover banner only. Uses the same 5-minute alert polling as tornado alerts.

## Winter storm alerts
Opt-in. Notifies once for each NWS winter storm, blizzard, ice storm, heavy/lake-effect snow, snow squall, wind chill or extreme cold watch or warning at the selected US location, with advice matched to the type. Advisories (e.g. Winter Weather Advisory) show in the popover banner only. Same 5-minute alert polling as the other US alerts.

## Heat alerts
Opt-in. Notifies once for each NWS heat advisory, watch or warning (including Excessive/Extreme Heat) at the selected US location, with advice matched to the level. Unlike the flood and winter alerts, advisories notify too, since a Heat Advisory is the common actionable level. Same 5-minute alert polling.

## Air quality & wildfire smoke alerts
Opt-in, worldwide (not US-only). Uses the Open-Meteo air quality API (US AQI, per-pollutant sub-indices). A popover banner appears whenever the current or next-6-hours AQI reaches the chosen level (101 / 151 / 201); with the toggle on, a notification is sent at the start of an episode and again if it worsens to a higher category, at most once per 12 hours otherwise. When fine particles (PM2.5) drive the AQI the alert is titled "Smoky air" (often wildfire smoke); ozone and dust are labelled as such. The data is model-based and cannot confirm that smoke is the source.

## UV index alerts
Opt-in, worldwide. The forecast now includes hourly UV and the daily peak, shown in the popover header. With the toggle on, one notification is sent per local day when the rest of today still has a UV peak at or above the chosen level (3/6/8/11), e.g. "UV index peaks at 10 (Very High) around 12 PM", with sun-protection advice. Nothing is sent once the peak has passed.

## Quiet hours
Optional daily window (default 10 PM – 7 AM) during which notifications are held back. Tornado and flash flood warnings/emergencies always come through. Held-back alerts are not marked as sent, so they are delivered after quiet hours end if still active. The morning and weekly summaries are scheduled at a time you choose and are not affected.

## Freeze warning
Opt-in. From 3 PM onward, one notification per evening when the forecast overnight low (through 9 AM the next morning) is at or below 32°F/0°C (freeze) or optionally 36°F/2°C (frost), with advice about plants, pipes and pets.

## Tomorrow preview
Opt-in evening notification (default 8 PM) with tomorrow's conditions, high/low (noting a change of 5° or more versus today), what to wear and umbrella advice. Scheduled like the morning summary and rebuilt after every refresh. Not affected by quiet hours.

## 15-minute rain alert
Opt-in. While enabled, 15-minute precipitation is checked every 5 minutes. If it is dry now and a 15-minute slot ending within the next 30 minutes reaches 0.1 mm, a notification such as "Rain starting in about 15 minutes (moderate) — grab an umbrella" is sent (snow is worded separately), at most once per 90 minutes and respecting quiet hours. 15-minute data is native in the US, central Europe and Japan; elsewhere it is interpolated from hourly data and less precise.

## Additional NWS alert categories (US only, opt-in)
- **Red flag & fire weather:** Red Flag Warning, Fire Weather Watch, and Fire Warning (wildfire evacuation guidance).
- **High wind:** High Wind and Extreme Wind watches/warnings and Wind Advisories. Wind chill is left to winter alerts.
- **Coastal hazards:** rip currents, high surf, beach hazards, small craft/gale/storm warnings, hazardous seas, storm surge, tsunami. Coastal flooding stays under flood alerts.
- **Dense fog:** Dense Fog and Freezing Fog advisories.
- Each NWS alert is announced once, by the first enabled category in priority order (tornado, flood, winter, heat, fire, wind, coastal, fog); the generic "Severe weather" toggle only announces alerts no dedicated category claimed. Fire Warning, Extreme Wind Warning, Tsunami Warning and Storm Surge Warning, like tornado and flash flood warnings, pass through quiet hours.

## Thunderstorms nearby (lightning risk)
Opt-in. Forecast-based, **not** real-time strike detection (no free strike feed is available). Uses the same 5-minute 15-minute-precipitation check as the rain alert: a notification when thunderstorm weather codes are forecast now or within the hour, at most once per 2 hours.

## Alerts for all saved locations
Opt-in ("Also watch my other saved locations"). The alert checks (rain, wind, UV, freeze, air quality, hurricanes, NWS alerts, 15-minute rain and thunderstorm) also run for every saved city; de-duplication is tracked per location and notifications are titled with the city. The popover, menu bar, tooltip and the morning/tomorrow/weekly summaries continue to follow the city you are viewing.

## Settings layout
Settings has two tabs. **General:** units, refresh, menu bar, launch at login, dress thresholds, saved locations. **Notifications:** delivery (test, quiet hours, all locations), daily summaries, rain & wind, official NWS alerts, and air/sun/cold/storm alerts.
