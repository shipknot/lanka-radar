# Development

How Lanka Radar is built, where its data lives and how releases work. What the app does is in the [README](../README.md); the decisions and progress are in [PLAN.md](PLAN.md).

## Requirements

- Python 3.12 or newer
- Flutter 3.44 (stable channel), Dart 3.12
- JDK 17 or newer
- Android SDK

## Getting started

```bash
git clone https://github.com/shipknot/lanka-radar.git
cd lanka-radar
python -m venv scrapers/.venv
source scrapers/.venv/bin/activate      # Windows (Git Bash): source scrapers/.venv/Scripts/activate
pip install -e "scrapers[dev]"

cd app
flutter pub get
flutter run
```

## Commands

| Task | Command |
| --- | --- |
| Python format | `ruff format .` (repo root) |
| Python lint | `ruff check .` |
| Scraper tests | `pytest scrapers` |
| Release tooling tests | `pytest scripts/release` |
| Run the scrapers live | `python -m lanka_radar run --data <scratch folder>` |
| App format | `dart format lib test` (in `app/`) |
| App analyze | `flutter analyze` |
| App tests | `flutter test` |
| App debug build | `flutter build apk --debug` |
| Regenerate the database code | `dart run build_runner build` (in `app/`, after changing the drift tables) |

CI (`.github/workflows/ci.yml`) runs all of these on every push to `main` and every pull request.

## Layout

```text
scrapers/          Python package that reads the sources (runs on GitHub Actions)
app/               Flutter app, Android only
scripts/release/   works out the next version and release notes
site/              published with the data on GitHub Pages: the front page, the privacy policy, switches.json
docs/              plan, this guide, the README's images
```

## Data

The scrape workflow (`.github/workflows/scrape.yml`) runs every hour (see [The hourly chain](#the-hourly-chain)) and commits to the `data` branch, which never merges into `main`:

| File | What it holds |
| --- | --- |
| `latest.json` | the newest 200 feed items, newest first |
| `items/<yyyy>/<mm>/<id>.json` | every feed item, one file each |
| `months/<yyyy>-<mm>.json` | every feed item of that month, newest first: the app's history |
| `months/index.json` | each month's item count and file hash, so the app downloads only the months that changed |
| `datasets/usd-lkr.json` | Frankfurter's copy of CBSL's daily USD/LKR rate since 1 January 2026, a backup that often runs days behind |
| `datasets/holidays.json` | public holidays from 2026 on, Poya days included; 2027's are the official list |
| `datasets/laugfs-gas.json` | Laugfs's gas prices by district, those before the last change and when it was seen |
| `datasets/weekly-gazettes.json` | the last ten weekly gazettes' vacancies and exams part, with its PDF in each language it is out in |
| `status.json` | each source's last run, last success, last error and failures in a row |
| `state/<name>.json` | the scrapers' own bookkeeping, not for the app |

The Pages workflow (`.github/workflows/pages.yml`) publishes the `data` branch, with the files in `site/` (the front page, the privacy policy and `switches.json`), at https://shipknot.github.io/lanka-radar/ after each successful scrape (Scrape starts it) and on changes to `site/`. It only reads the branch, and the app reads the data from there.

Feed items are news: a gazette (fuel price revisions included), a USD/LKR move of 2% or more in a week, an exam notice. Gazettes become items only when they belong to a daily-life group: prices, taxes and imports; energy and utilities; wages and labour; elections. Exam notices become items for school exams (O/L, A/L, Grade 5 scholarship, GIT) and the department's own press releases and notices; a timetable's exam days, read once from its PDF, go in its data as `days`. The weekly gazette's Part I (IIA) brings one item per vacancy (under jobs) and per examination notice (under exams), with its page in the PDF and the closing date for applications. A title set like the text counts only when it is centred under its department, or names one, and the notice gives a closing date. A new Litro price list is an item too, its prices read off the list's image with OCR (Tesseract, on GitHub's runner) for every district and cylinder size. Laugfs's price list is a table on its site: its current prices are a dataset, and a change becomes an item.

Each gazette item's PDFs are read once: the title on page 1 becomes the headline when the list only names the issuer, and in price gazettes (CAA orders, fuel revisions) the price table becomes key numbers, and a CAA order's sentence says what it is about (`data.goods`). The English PDF's first 10 pages are kept as text (`texts/`, by month) so the app can search inside gazettes. Tamil titles come from an old Bamini-encoded font, converted to Unicode with Open-Tamil, or from Arial Unicode MS, whose text in these PDFs is scrambled, so it is read from the glyph IDs instead.

CEYPETCO's fuel prices, CBSL's rate search and CBSL's Daily Price Report only answer inside Sri Lanka, so the workflow (on GitHub's servers abroad) can't read them. The app reads them on the phone during its sync: the fuel prices, with CEYPETCO's list of past ones for a year's graph, fill Prices (fuel price changes reach the feed as fuel revision gazettes), the same-day USD/LKR rate makes the same rate items, with the same IDs, as the workflow's backup copy, so a copy from either side is recognized, and each weekday's price report (a PDF, read with PDFium) adds the retail prices of everyday food at Pettah, Dambulla, Narahenpita and Negombo to the Prices tab. HARTI's daily bulletin (also a PDF, also out of reach from GitHub) adds the wholesale prices of vegetables at ten economic centres and of rice and dried foods at Pettah. The Public Service Commission's site has refused servers abroad since November 2026, so the phone reads its list of announcements, every six hours at most. Only calls for applications become items (`jobs-psc-<day>-<title>`); its "recruitments" are lists of people already appointed. A source that fails 3 runs in a row fails one run, so GitHub emails you; after that its failures are only recorded in `status.json`, and the app flags the source. A source the phone reads is flagged only once it has answered on that phone, since a phone abroad never reaches any of them.

### The hourly chain

GitHub starts scheduled runs late and skips most of them when it is busy: with an hourly cron, Scrape ran about three times a day. So the Hourly workflow (`.github/workflows/hourly.yml`) starts it. Each Hourly run waits an hour in the `hourly` environment, whose wait timer holds no runner and isn't billed, then starts the next Hourly run and a Scrape run. Scrape keeps its own schedule as a fallback, and each Scrape run starts an Hourly run if none is waiting, which restarts the chain after a GitHub hiccup and starts it the first time.

It needs one setting, made once by a repository admin: Settings > Environments > New environment, named `hourly`, with a wait timer of 60 minutes. An Hourly run that didn't wait stops the chain instead of starting the next run at once.

Only an Hourly run less than two hours old counts as waiting. GitHub sometimes leaves a run stuck in its queue for good (an Hourly and a Scrape run on 7 December 2026); counted as waiting, such a run kept every later check from starting the chain again, and Scrape fell back to its schedule for nine days.

GitHub emails a failed run only to whoever started it, and the chain's runs are started by GitHub's bot, so their scrapers run with `--no-alert`: an outage that reaches 3 failures in a row fails the next scheduled or manual run instead, once.

### Pausing a source the phone reads

If a source the phone reads misbehaves at scale, or its site asks for fewer requests, every phone can be told to leave it alone without an app update. Add its name to `site/switches.json` and merge that to `main`:

```json
{
  "paused": ["edlcare"]
}
```

The names are `ceypetco` (fuel prices), `cbsl` (USD/LKR), `cbsl-market` (the price report), `harti` (wholesale prices), `edlcare` (power cuts; `edlcare-around` for only the areas around a place, which the phone reads while Power is open) and `psc` (jobs). The Pages workflow publishes the file, each phone reads it at the start of its next sync (within about an hour), and the paused source isn't called: its section keeps what it had and says "paused", its row on Sources says "Paused", and it raises no warning. Take the name out to resume. A missing or unreadable file pauses nothing; a phone that can't reach the data site keeps the copy it read last.

## Git workflow

- `main` is always releasable. Work happens on short branches named `feat/...`, `fix/...`, `docs/...` or `chore/...` and lands through a pull request once CI passes.
- Pull requests are squash-merged, so each becomes one commit on `main` whose message is the PR title. Titles follow [Conventional Commits](https://www.conventionalcommits.org/), checked by `.github/workflows/pr-title.yml`.
- The `data` branch belongs to the scrape workflow. Never commit to it by hand or merge it into `main`.
- Version tags (`vX.Y.Z`) are created only by the release workflow.

## Releases

Every push to `main` that ships a change publishes a release (`.github/workflows/release.yml`). The commit types since the last tag decide the version:

| Commit type | Release |
| --- | --- |
| `fix`, `perf`, `revert` | patch (0.1.1) |
| `feat` | minor (0.2.0) |
| `feat!:` or a `BREAKING CHANGE:` footer | major (1.0.0) |
| `docs`, `chore`, `ci`, `test`, `refactor`, `style`, `build` | none |

- Only commits that change `app/` count, so scraper and tooling work never publishes an app release.
- The first release uses the version in `app/pubspec.yaml` once there is a `feat` or `fix` to ship. A pubspec version above the computed one wins, so a version can still be forced by hand.
- The Android version code is `major * 1000000 + minor * 1000 + patch`, so it always grows.
- Each release carries the signed `lanka-radar-X.Y.Z.apk` (for 64-bit ARM phones), `lanka-radar-X.Y.Z.aab` (the bundle for Google Play, every CPU type, uploaded there by hand) and `SHA256SUMS.txt`. Both are signed with the same key and carry the same version code, so a phone can move between them without reinstalling. Notes come from `CHANGELOG.md` when it has a section for the version, otherwise from the commits.

### Google Play

The app is on Google Play in Sri Lanka, published by ShipKnot; its closed test track stays open in every country. The workflow never uploads to Play, so a release reaches Play's users only once its bundle is uploaded by hand: in Play Console, Test and release > Production > Create new release, upload `lanka-radar-X.Y.Z.aab` from the GitHub release, add release notes (500 characters at most) and save, then Send changes for review on the Publishing overview. Google reviews every update, usually within a few days, and an approved one goes live at once (managed publishing is off). Play App Signing holds a copy of the release key, so Play's builds are signed like the APK. The listing's texts and Play Console answers are in `docs/store/listing.md`; the description may link only to sites that open from abroad, since Play's reviewers check each link from outside Sri Lanka.

### Signing key (one time)

Android only installs an update signed with the same key as the installed app, so every release uses one key. Create it once and keep a backup somewhere safe:

```bash
keytool -genkeypair -v -keystore lanka-radar-upload.jks -alias upload -keyalg RSA -keysize 4096 -validity 10000
```

Then add four repository secrets (Settings > Secrets and variables > Actions):

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | output of `base64 -w0 lanka-radar-upload.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | the keystore password |
| `ANDROID_KEY_ALIAS` | `upload` |
| `ANDROID_KEY_PASSWORD` | the key password |

Until they exist, a release that is due is skipped with a warning instead of failing. For local release builds, create `app/android/key.properties` (gitignored):

```properties
storePassword=...
keyPassword=...
keyAlias=upload
storeFile=/absolute/path/to/lanka-radar-upload.jks
```

Without that file, release builds are signed with the debug key.

## The README's images

The screenshots and GIFs in `docs/readme/` are the app's own screens, rendered from its code with a database filled from the live sources on the day, so they show real prices and notices. The place for power cuts and the cuts it had are samples; those around it are real.
