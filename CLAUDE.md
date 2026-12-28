# Lanka Radar

Personal Android app that tells you when Sri Lankan official sources publish something new. Python scrapers run on GitHub Actions and commit JSON to the `data` branch; the Flutter app reads it. Progress and decisions are in `docs/PLAN.md`: tick items as they land and log design changes there.

## Commands

```bash
# Python, from the repo root with scrapers/.venv active
pip install -e "scrapers[dev]"
ruff format .                 # CI fails on unformatted code
ruff check .
pytest scrapers
pytest scripts/release
python -m lanka_radar run --data <scratch folder>   # live run; never point it into the repo

# App, from app/
flutter pub get
dart format lib test          # CI fails on unformatted code
flutter analyze               # strict mode, must be clean
flutter test
flutter build apk --debug
dart run build_runner build   # after changing the drift tables; the generated code is committed
```

Scraper tests live in `scrapers/tests/` and run on saved fixtures in `scrapers/tests/fixtures/`, never on live sites. Dart tests mirror `lib/` under `app/test/`.

## Architecture rules

- Only GitHub and the app. No servers, accounts, Firebase, analytics, crash reporting or AI services.
- Scrapers write only to the `data` branch, through the scrape workflow. `main` holds code only.
- Scrape runs every hour from the Hourly workflow's chain (`hourly.yml`: each run waits on the `hourly` environment's 60 minute wait timer, then starts the next run and Scrape); Scrape's own schedule is the fallback and restarts the chain. The chain's runs scrape with `--no-alert`, since GitHub emails a failed run only to whoever started it (docs/DEVELOPMENT.md, "The hourly chain").
- The Pages workflow publishes the `data` branch, with `site/` (the front page, the privacy policy, `switches.json`), at `shipknot.github.io/lanka-radar/`. It only reads `data`.
- `site/switches.json` is the remote off-switch: a phone source named in its `paused` list isn't called by any phone from its next sync on (docs/DEVELOPMENT.md, "Pausing a source the phone reads"). A new phone source gets a status name the file can use, and goes through the repository's `_read` so a pause stops it.
- One module per source in `scrapers/src/lanka_radar/sources/`, with a `NAME` and `run(web, store, today)`. Parsing lives in pure functions tested against saved responses in `scrapers/tests/fixtures/` (kept byte for byte: `-text` in `.gitattributes`). Shared code (HTTP client `web.py`, item model, `store.py`) lives in the package, not in the source modules.
- Feed items are news (a price change, a big rate move, a gazette, an exam notice). Current values belong in `datasets/`, not in the feed.
- Gazette PDFs are read in `pdfs.py`, once per gazette (cached in `state/gazette-pdfs.json`, read again only when its files change, or once when a reader version bump (`READER`) can improve it: a missing Tamil title, price labels), at most `PDF_BUDGET` per run. Tamil text is trusted from Bamini-encoded fonts (converted with Open-Tamil) and from Arial Unicode MS read by glyph ID (the PDFs' text maps for it are scrambled); Tamil in any other font is never used as a headline. The English PDF's first pages are kept as text for search (`text/`, bundled by month in `texts/`).
- documents.gov.lk's TableDataAction client (shared by the extraordinary and weekly gazettes) lives in `documents.py`. Litro's price list is an image, read with Tesseract OCR (`ocr.py`), installed on the workflow's runner and in CI; locally its test is skipped unless `tesseract` is on PATH or named by `TESSERACT`.
- GitHub's runners are abroad. Sources that only answer inside Sri Lanka (CEYPETCO's fuel prices, CBSL's rate search and price reports, HARTI's daily bulletin, the PSC's homepage since November 2026) are read by the app on the phone, never by the workflow. Items the app makes use the same IDs as the workflow's (USD/LKR moves and PSC recruitments; fuel changes come in as gazettes). A site that starts refusing servers abroad moves to the phone the same way. Before building a new source into the workflow, check it loads from servers abroad (check-host.net works).
- Be polite to government sites: a user agent that names the project, retries with backoff, never re-download a PDF already seen.
- Item IDs are stable and built from the source's own IDs. Changing the ID scheme needs a log entry in the plan.
- The app reads only `shipknot.github.io/lanka-radar/...`, where the Pages workflow publishes the `data` branch. No tokens or keys in the app.
- Notifications are local, from a WorkManager sync. No push service.

## Git workflow and releases

- Branches `feat/...`, `fix/...`, `docs/...`, `chore/...` off `main`; a pull request, CI green, then squash merge with a Conventional Commit title.
- The commit type decides the release (docs/DEVELOPMENT.md, Releases): `feat` is minor, `fix`/`perf`/`revert` patch, `!` or `BREAKING CHANGE:` major, everything else none. Pick the type honestly. Only commits that change `app/` count toward releases.
- Never commit to `data`, never create `v*` tags by hand, and never change the version in `app/pubspec.yaml` unless asked to force one.
- Release logic lives in `scripts/release/` (Python, standard library only). Change it test-first in `scripts/release/test_version.py`.

## Constraints

- Fully free: public repo, GitHub-hosted standard runners, no paid services, nothing that needs a card.
- Workflows pin `ubuntu-24.04`. Moving to a newer runner image is its own change, tested first.
- Android only.
- Add a package (pip or pub) only in the change that first uses it.
- Declare an Android permission only in the change that uses it.
- Check versions and APIs against current docs (Context7) before adding or upgrading a dependency or a GitHub Action.

## Conventions

- Python 3.12+, type hints on public functions, ruff for format and lint (`ruff.toml` at the root), pytest.
- Flutter: app shell in `lib/app/`, shared code in `lib/core/`, feature-first folders (`lib/features/<feature>/`), one Cubit per screen (Bloc only when events need it), package imports, `Equatable` state.
- UI: Material 3, minimal and calm, short labels, no explanatory paragraphs on screens. Icons come from `AppIcons` (Phosphor), text styles from `AppText`, shared pieces from `lib/app/kit.dart` and durations from `Motion`; orange is only for a price rise, a closing date and a power cut.
- Plain ASCII punctuation in code, comments, docs and commits: no em or en dashes, arrows, smart quotes or emoji.
- Line endings are LF (enforced by `.gitattributes`).
- Commits: small, imperative subject, ending with Claude's `Co-Authored-By: Claude <model> <noreply@anthropic.com>` line. Never commit or push without asking.
- Git identity is `ThivaaVipul` with the GitHub noreply email (`114325514+ThivaaVipul@users.noreply.github.com`), set in this repo's git config. The repo is public, so no personal email in commits or files. Don't use `gh` or browser tools for GitHub.
