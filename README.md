<p align="center">
  <img src="docs/readme/banner.png" alt="Lanka Radar: Sri Lanka's official updates, on your phone as they land" width="100%">
</p>

<p align="center">
  <a href="https://github.com/shipknot/lanka-radar/releases/latest"><img src="https://img.shields.io/github/v/release/shipknot/lanka-radar?style=flat-square&label=release&color=0F766E" alt="Latest release"></a>
  <a href="https://github.com/shipknot/lanka-radar/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/shipknot/lanka-radar/ci.yml?branch=main&style=flat-square&label=CI" alt="CI status"></a>
  <img src="https://img.shields.io/badge/Android-7.0%2B-0F766E?style=flat-square" alt="Android 7.0 or newer">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/shipknot/lanka-radar?style=flat-square&color=0F766E" alt="MIT license"></a>
</p>

<p align="center">
  Fuel and gas prices, the rupee, market and wholesale prices, gazettes, exams, jobs, holidays and power cuts.<br>
  Lanka Radar reads Sri Lanka's official sources every hour and tells you what changed.
</p>

<p align="center">
  <a href="https://play.google.com/store/apps/details?id=app.lankaradar"><b>Get it on Google Play</b></a>
  &nbsp;&nbsp;|&nbsp;&nbsp;
  <a href="https://github.com/shipknot/lanka-radar/releases/latest"><b>Download the APK</b></a>
  &nbsp;&nbsp;|&nbsp;&nbsp;
  <a href="#what-it-watches">What it watches</a>
  &nbsp;&nbsp;|&nbsp;&nbsp;
  <a href="#how-it-works">How it works</a>
  &nbsp;&nbsp;|&nbsp;&nbsp;
  <a href="docs/DEVELOPMENT.md">Build it yourself</a>
</p>

## One look, everything that changed

<table>
  <tr>
    <td align="center" width="33%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/readme/today-dark.png">
        <img src="docs/readme/today-light.png" alt="Today: petrol, diesel, the dollar and the next holiday, a job closing in two days, then the latest notices" width="230">
      </picture>
      <br><b>Today</b>
      <br><sub>What matters most first, then only what is new or coming</sub>
    </td>
    <td align="center" width="33%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/readme/prices-dark.png">
        <img src="docs/readme/prices-light.png" alt="Prices: petrol over a year on one large graph, then the foods moving fastest" width="230">
      </picture>
      <br><b>Prices</b>
      <br><sub>Fuel, food, gas and the dollar, with a graph to slide along</sub>
    </td>
    <td align="center" width="33%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/readme/notices-dark.png">
        <img src="docs/readme/notices-light.png" alt="Notices: the job that closes first on a card, then the latest in plain titles" width="230">
      </picture>
      <br><b>Notices</b>
      <br><sub>Jobs and exams before they close, gazettes in plain titles</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/readme/dates-dark.png">
        <img src="docs/readme/dates-light.png" alt="Dates: a whole year on one screen, its holidays and long weekends marked" width="230">
      </picture>
      <br><b>Dates</b>
      <br><sub>The whole year at a glance; tap a month for all there is in it</sub>
    </td>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/readme/power-dark.png">
        <img src="docs/readme/power-light.png" alt="Power: a radar of the cuts around a place, why its power is off and when it should be back" width="230">
      </picture>
      <br><b>Power</b>
      <br><sub>The cuts around you, why they happen and when the power is due back</sub>
    </td>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/readme/sources-dark.png">
        <img src="docs/readme/sources-light.png" alt="Sources: every source on a radar, nearer the centre the fresher" width="230">
      </picture>
      <br><b>Sources</b>
      <br><sub>Every source on a radar: the nearer the centre, the fresher</sub>
    </td>
  </tr>
</table>

<p align="center"><sub>Real prices, notices and power cuts from 28 December 2026; the place and its past cuts are samples. The app follows your phone's light or dark theme, as these pictures follow yours.</sub></p>

## In motion

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/readme/power.gif" alt="The Power radar sweeping over the cuts around a place" width="340">
      <br><sub>Power: the sweep passes each cut around your place, planned work in orange</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/readme/prices.gif" alt="A finger sliding along the petrol graph, then diesel taking its place" width="340">
      <br><sub>Prices: slide along the graph to read a day, tap a price to see its own</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="docs/readme/dates.gif" alt="A month growing out of the year, then the next month" width="340">
      <br><sub>Dates: a month grows out of the year and back into it</sub>
    </td>
    <td align="center">
      <img src="docs/readme/sources.gif" alt="The Sources radar turning once, each source a dot" width="340">
      <br><sub>Sources: each dot is a source, nearer the centre the fresher</sub>
    </td>
  </tr>
</table>

## What it watches

| What | From | In the app |
| --- | --- | --- |
| Fuel prices | CEYPETCO | Every product and its history; an alert when one changes |
| US dollar | Central Bank of Sri Lanka | The day's rate and its history; an alert when it moves 2% in a week |
| LP gas | Litro and Laugfs | Your district's prices from both, side by side; an alert on a new list |
| Market prices | Central Bank's Daily Price Report | Everyday food at Pettah, Dambulla, Narahenpita and Negombo, and what moved most in a week |
| Wholesale prices | HARTI | Vegetables at ten economic centres, rice and dried foods at Pettah |
| Gazettes | Department of Government Printing | Price orders and daily-life gazettes in English and Tamil, searchable inside |
| Vacancies and exams | The weekly gazette | Each notice with its closing date, one alert a week |
| School exams | Department of Examinations | Notices, timetables and exam days on the calendar |
| Jobs | Public Service Commission | Calls for applications |
| Holidays | Public holiday calendar | Long weekends, and a reminder the evening before |
| Power cuts | CEB (EDLCare) | Cuts at your places and around them, your hours without power, and load shedding with 30 minutes' notice |

## How it works

```mermaid
flowchart LR
    sites["Official sites<br>gazettes, exams, jobs,<br>LP gas, holidays"]
    actions["GitHub Actions<br>every hour"]
    data[("data branch<br>JSON")]
    phone["Lanka Radar<br>on your phone"]
    local["Sources only reachable<br>in Sri Lanka: fuel, USD/LKR,<br>market, wholesale, power"]
    alerts["Alerts"]
    sites --> actions --> data --> phone --> alerts
    local --> phone
```

- **Every hour** a GitHub Actions workflow reads the sources and commits what changed to the `data` branch as JSON. Each gazette's PDF is read once, for its English and Tamil titles, its price tables and the text of its first pages.
- **On the phone** the app syncs with that branch in the background and reads the sources that only answer inside Sri Lanka itself. Everything stays offline: search goes inside the gazettes, and the official PDFs open in the app.
- **Alerts** are local notifications from that sync: a price change, a new gazette or exam notice, a holiday tomorrow, a power cut at your place. Each kind has its own switch, and quiet hours hold them overnight.

## Private by design

- No account, no sign-in, no ads, no analytics.
- No server of its own: just GitHub, the official sources and OpenStreetMap's tiles for the map.
- Your places stay on your phone. Sharing a power cut names the CEB area, never your place.
- The details are in the [privacy policy](https://shipknot.github.io/lanka-radar/privacy/).

## Install

- **Google Play**, in Sri Lanka: [Lanka Radar on Google Play](https://play.google.com/store/apps/details?id=app.lankaradar). Play keeps it up to date.
- **APK**, anywhere: download it from the [latest release](https://github.com/shipknot/lanka-radar/releases/latest), open it and allow installs from your browser or file manager when Android asks. It needs Android 7.0 or newer on a 64-bit (arm64) phone, and a new release installs over the old one and keeps your data.

Both are signed with the same key, so you can move from one to the other without uninstalling. For alerts on time, set the app's battery use to **No restrictions** (on Xiaomi phones, turn on **Autostart** too).

## Build it yourself

```bash
git clone https://github.com/shipknot/lanka-radar.git
cd lanka-radar/app
flutter pub get
flutter run
```

The scrapers, the data branch, tests and releases are in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md); the plan and every decision behind it in [docs/PLAN.md](docs/PLAN.md).

## Credits

Gazettes from the Department of Government Printing, fuel prices from CEYPETCO, LP gas prices from Litro and Laugfs, exchange rates and market prices from the Central Bank of Sri Lanka, wholesale prices from HARTI, exam notices from the Department of Examinations, calls for applications from the Public Service Commission, power cuts from the CEB's EDLCare, and holidays from Google's public Sri Lanka holiday calendar. Lanka Radar is not affiliated with any of them, and every item links to its official source.

## License

The code is MIT licensed: see [LICENSE](LICENSE). The name "Lanka Radar" and its radar icon are not covered by it, so a copy published elsewhere needs its own name and icon.
