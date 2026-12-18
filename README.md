# Local on the 8s (iOS)

SwiftUI shell that loads the bundled `Resources/index.html` weather page
full-screen in a WKWebView. Display name: Local on the 8s.
Bundle ID: `com.localonthe8s.app`. Version 1.0 (build 1), portrait only.

## Weather data sources

The bundled page fetches its weather client-side over https from:

- **National Weather Service (NWS)** — api.weather.gov hourly/daily
  forecasts, gridpoint rain/thunder/gusts, and alerts.
- **Open-Meteo** — model forecast, past-rain archive, and air quality.
- **NOAA SPC / WPC** — mapservices.weather.noaa.gov severe outlook,
  excessive-rainfall outlook, and 5-day rain total (JSONP).
- **Nominatim (OpenStreetMap)** — place search and reverse lookup.

Two sources from the web version are **not** in the IPA, on purpose:
Microsoft/MSN weather needs an API key, and RainDrop blocks direct fetching
from the phone. The IPA does not pretend otherwise — it runs on NWS +
Open-Meteo only.

## Location

The page uses `navigator.geolocation` to show weather where you are.
WKWebView has no public delegate hook for geolocation; WebKit serves it from
the app's own CoreLocation authorization, so the app requests when-in-use
permission on first launch (`NSLocationWhenInUseUsageDescription` in
`project.yml`: "Local on the 8s uses your location to show weather where you
are."). If permission is granted after the page already loaded, the shell
reloads the page once so it can pick up the real location. If permission is
denied, the page falls back to its own place search.

## Building the IPA

Primary route: Codemagic (`codemagic.yaml`, workflow "Build unsigned IPA",
mac_mini_m2) builds an unsigned `LocalOnThe8s.ipa` (XcodeGen + xcodebuild,
signing disabled) for sideloading with iloader / SideStore / LiveContainer.
The package step checks that `Resources/index.html` is inside the .app and
that `UILaunchScreen`, `CFBundleDisplayName`, and
`NSLocationWhenInUseUsageDescription` are in the built Info.plist.

To update the weather page: replace `Resources/index.html` with the new
standalone HTML, commit, and push, then start the Codemagic workflow.

## Professional finish

- App icon: original "Local on the 8s" artwork (1024px, no alpha) — deep
  navy night sky, sun/cloud/rain badge, bold white 8s.
- True launch screen (`UILaunchScreen` in `project.yml`): dark navy
  `LaunchBackground` (#071426) with the centered `LaunchLogo` (transparent,
  edge-feathered so it blends into the background), respecting safe area,
  followed by the Liquid Glass loading card while the page loads.
- Modern iOS look: Liquid Glass native shell (glass loading card, floating
  glass reload button, dark navy backdrop), deployment target iOS 26.0.
  Glass APIs use availability checks with an ultraThinMaterial fallback.
- Dark interface style and light-content status bar throughout.
- `NSAllowsArbitraryLoads` is false: the page only talks to https weather
  APIs. External http(s) links open in Safari; the bundled page stays in-app.
- Persistent WKWebView data store, so saved places/settings survive
  relaunches.

## Not included: home-screen widget

There is no WidgetKit widget in the IPA. A widget extension in an unsigned,
sideloaded IPA is not reliable: app extensions and the App Group entitlement
a widget needs are stripped or broken when the IPA is re-signed for
sideloading, so the widget would install broken or not at all.
