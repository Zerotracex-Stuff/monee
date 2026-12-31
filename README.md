# Monee

Monee is an offline-first personal finance app built in Flutter — a ground-up remaster of the open-source Cashew budgeting app, set in a quiet ink-on-paper design language with extra tools.

## Features

- **Accounts** — cash, bank, cards, wallets and more in any of 58 currencies, with archiving and balance adjustments.
- **Transactions** — expenses, income, transfers, refunds, subscriptions, upcoming items and recurring schedules; split-category support, receipts and notes.
- **Budgets** — weekly to yearly periods, category limits, rollover, pinning and per-period progress.
- **Goals** — savings, lending and borrowing goals backed by real ledger contributions.
- **Insights** — spending donuts, cash-flow bars, category trends, heatmaps and month-over-month comparisons.
- **Automation** — smart title → category rules, one-tap templates and a bank-message parser.
- **Money tools** — currency converter with live rate refresh, loan/EMI calculator, compound interest and a bill splitter.
- **Data** — JSON backup/restore, CSV export and import, upcoming/recurring timeline and an activity log.
- **Privacy** — everything lives in local SQLite; PIN lock and "hide amounts" mode included.
- **Guided setup** — first-run onboarding collects your name, base currency and first account (type, name and starting balance) so the ledger starts with your numbers.
- **Demo mode** — load a rich sample ledger from onboarding or settings; a floating **Exit demo** button clears the sample data and returns to onboarding.
- **Quick entry** — the add-transaction screen keeps amount, type, category, account, date/time, repeat, paid state, note and receipt on one compact card, with type, account and repeat pickers in sheets.
- **Design** — a warm neutral ramp with one mint accent, Sora figures on Manrope text, a single deep-ink balance card, slowly drifting ambient light, translucent glass cards, a blurred glass dock and sheets, shared-element receipt transitions, receding stack pages and haptics throughout.
- **Performance** — ambient light repaints its own layer at ~12fps and pauses when hidden, glass is a translucent fill instead of per-card backdrop blur (real blur only on the dock and open sheets), numbers are tabular text with no per-character animation, the activity list builds lazily and tabs stay alive without rebuilding each other.

## Build & release

All builds and tests run in GitHub Actions — no local Flutter toolchain is required.

- `.github/workflows/ci.yml` runs `flutter analyze` and `flutter test` on pushes and pull requests to `main`.
- `.github/workflows/release.yml` runs on `v*` tags (or manually with a version input), verifies, builds `app-release.apk`, renames it to `Monee-vX.Y.Z.apk` and publishes it to **GitHub Releases** (never as a workflow artifact).

```bash
git tag v1.0.0
git push origin v1.0.0
```

Release APKs are signed with a stable release keystore stored in GitHub Actions secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) and written to `android/key.properties` during the build, so newer versions install as updates over older ones. Local builds without `android/key.properties` fall back to the debug keystore. Version codes are derived from the semver tag (`major * 10000 + minor * 100 + patch`).

## Tech

- Flutter 3.50.4 / Dart 3.14.4, Material 3
- `provider` state management, `sqflite` storage, `shared_preferences` settings
- Custom-painted charts, no code generation
- Bundled Manrope and Sora variable fonts (SIL OFL)

## License

MIT
