# Monee

[![Visit the Monee website](https://img.shields.io/badge/WEBSITE-zerotracex--stuff.github.io%2Fmonee-086B5A?style=for-the-badge&logo=googlechrome&logoColor=white)](https://zerotracex-stuff.github.io/monee/)

Monee is an offline-first personal finance app built in Flutter — a ground-up remaster of the open-source Cashew budgeting app, set in a quiet ink-on-paper design language with extra tools.

## Features

- **Accounts** — cash, bank, cards, wallets and more in any of 58 currencies, with archiving and **balance corrections**: open an account's menu → *Update current balance*, enter what is actually left, and Monee posts one paid *Balance correction* entry for the difference while keeping every past transaction. Corrections are excluded from budgets and spending insights.
- **Transactions** — expenses show a red minus and income a mint plus in Activity, with transfers, refunds, subscriptions, upcoming items and recurring schedules; split-category support, receipts (take a photo with the camera or pick one from the gallery) and notes, plus an **Exclude from budgets** switch for entries that should stay out of budget spending and safe to spend.
- **Budgets** — weekly to yearly periods, category limits, rollover, pinning and per-period progress.
- **Goals** — savings, lending and borrowing goals backed by real ledger contributions.
- **Insights** — a Home widget with income, spending, net, the monthly trend and top categories, plus the Insights tab with spending donuts, cash-flow bars, category trends, heatmaps and month-over-month comparisons.
- **Automation** — smart title → category rules, one-tap templates and a bank-message parser (also used when you share a message into Monee).
- **Money tools** — currency converter with live rate refresh, loan/EMI calculator, compound interest and a bill splitter.
- **Data** — JSON backup/restore, CSV export and import, upcoming/recurring timeline and an activity log.
- **Home accounts & customization** — a horizontally scrolling row of per-account balance cards sits under Total balance. Tap **Customize Home** (tune icon on Home, or Settings → Customize Home) to show or hide every Home section, drag sections into your own order, and choose exactly which accounts count in **Total balance** and which appear in the **account strip**; the Android home-screen widget uses the same customized total.
- **Safe to spend & cash-flow forecast** — the Home card turns your remaining budgets and unpaid bills into a daily allowance that follows each budget’s own period (weekly budgets use days left in the week and bills due before the week ends, monthly budgets use the month, and mixed periods show a per-budget breakdown), then projects your balance 30 or 60 days ahead from unpaid items and recurring schedules. The Home card keeps today’s allowance on its own; tapping it opens the cash-flow sheet with the lowest projected balance and every upcoming money movement.
- **Bill reminders & auto-post** — local Android notifications remind you when unpaid bills and recurring payments are due (including today's overdue-by-time items), restored after reboot or app update. Due recurring subscriptions, bills and recurring income can post automatically when Monee opens and on resume, or in one tap from the Upcoming section.
- **Home-screen widgets & quick capture** — add Monee widgets to your Android launcher: the **Monee balance** widget shows your total (masked when amounts are hidden) with one-tap **+** and **Scan & pay** buttons; the **Monee Scan to Pay** widget opens the UPI QR scanner directly; and the **Monee accounts** widget lists up to four account balances at a glance, with a quick add button. Hidden savings never appear on widgets. Long-press the Monee icon for **New transaction** and **Scan & pay** launcher shortcuts, or **share a bank alert / payment SMS** into Monee from any app to open the floating editor pre-filled by the message parser.
- **Scan & pay (UPI)** — scan any UPI payment QR with the camera or pick a QR image from the gallery, starting from the QR icon on Home, the **Scan & pay** home-screen widget or launcher shortcut, **More → Scan & pay**, **Scan & pay** in a new transaction, or the gallery button in the scanner. Review the payee, amount (locked when the QR sets one), title, account and category in a compact sheet that fits on one screen: accounts sit in small horizontal pills with their live balances, categories in a short chip row, and the swipe-to-pay control floats in a rounded glass capsule at the bottom with a mint glow that builds as you drag. Before you swipe, Monee shows the balance left in the selected account after this payment and warns you if there isn't enough money. Monee never processes the payment or asks for a UPI PIN; as soon as the UPI app opens, Monee records the expense as paid. If the payment didn’t go through, edit or remove the entry in Activity. You can attach an optional receipt photo with the camera or from the gallery before paying. For each UPI ID Monee remembers the title and category you used, open-amount QR codes focus the amount box straight away, and you can keep a default UPI app to open directly or let Android show its chooser each time. **Settings → Scan & pay** turns the feature on or off and chooses the default account, category and UPI app (last used, always use a specific one, or ask every time), plus a reset for the remembered choices. Non-UPI QR codes are rejected, and ledger entries convert the INR amount to the selected account's currency when needed.
- **Privacy** — everything lives in local SQLite; PIN lock with optional **fingerprint/face unlock** on the lock screen, **Hide in app switcher** (blurred recents previews and blocked screenshots via `FLAG_SECURE`), "hide amounts" mode and **Hidden savings** (secret accounts that vanish from balances, activity, insights, budgets and pickers until revealed for the session, optionally gated by your PIN).
- **Guided setup** — first-run onboarding collects your name, base currency and first account (type, name and starting balance) so the ledger starts with your numbers.
- **Demo mode** — load a rich sample ledger from onboarding or settings; a floating **Exit demo** button clears the sample data and returns to onboarding.
- **Quick entry** — add/edit and transaction details open as bottom-anchored sheets with a drag handle and rounded top over the receding ledger; tap outside, swipe down from the handle or use the close button to dismiss. The built-from-scratch transaction sheet puts the amount in a focused ink card with the type switch inside it, keeps categories in their own strip, gathers title, account, date/time, repeat, paid state, note and receipt in one quiet card, and enables Save only once an amount is entered.
- **Design** — a warm neutral ramp with one mint accent, Sora figures on Manrope text, a single deep-ink balance card, slowly drifting ambient light, translucent glass cards, a blurred glass dock and sheets, shared-element receipt transitions, receding stack pages, floating transaction details and haptics throughout.
- **In-app updates** — **Check for updates** (Settings → About, or More → Updates) asks GitHub Releases for the latest version, shows what's new, downloads the APK with progress, checks its SHA-256 digest when GitHub provides one, and launches Android's package installer. `REQUEST_INSTALL_PACKAGES` plus a `FileProvider` back the install flow; the version shown in the app lives in `lib/app_version.dart`.
- **Performance** — ambient light repaints its own layer at ~12fps and pauses when hidden, glass is a translucent fill instead of per-card backdrop blur (real blur only on the dock and open sheets), numbers are tabular text with no per-character animation, the activity list builds lazily and tabs stay alive without rebuilding each other.

## Build & release

All builds and tests run in GitHub Actions — no local Flutter toolchain is required.

- `.github/workflows/ci.yml` runs `flutter analyze` and `flutter test` on pushes and pull requests to `main`.
- `.github/workflows/release.yml` runs on `v*` tags (or manually with a version input), verifies, builds `app-release.apk`, renames it to `Monee-vX.Y.Z.apk` and publishes it to **GitHub Releases** (never as a workflow artifact).
- `.github/workflows/site.yml` renders real screenshots from the app's own widgets (`tool/screenshots_test.dart`, with the bundled demo ledger and fonts) and deploys the landing page in `site/` to **GitHub Pages** at https://zerotracex-stuff.github.io/monee/.

```bash
git tag v1.0.0
git push origin v1.0.0
```

Release APKs are signed with a stable release keystore stored in GitHub Actions secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) and written to `android/key.properties` during the build, so newer versions install as updates over older ones. Local builds without `android/key.properties` fall back to the debug keystore. Version codes are derived from the semver tag (`major * 10000 + minor * 100 + patch`); the release workflow also checks that `lib/app_version.dart` matches the tag so the in-app updater always compares against the right version.

## Tech

- Flutter 3.50.4 / Dart 3.14.4, Material 3
- `provider` state management, `sqflite` storage, `shared_preferences` settings
- Custom-painted charts, no code generation
- Bundled Manrope and Sora variable fonts (SIL OFL)

## License

MIT
