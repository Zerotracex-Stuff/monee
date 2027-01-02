# Monee launch video — Scan & Pay script + production brief

- **Product:** Monee v1.10.3 (build 24), Android UPI Scan & Pay + personal finance ledger
- **Format:** 9:16 vertical · 1080×1920 · 30 fps · 57 seconds
- **Audio:** English voiceover + burned-in English captions + music/SFX
- **Primary placement:** Shorts / Reels / TikTok
- **Goal:** Make Scan & Pay the reason to install Monee, then prove in one fast second half that Monee also tracks the rest of your money properly.
- **One-line promise:** Scan a UPI QR, pay in your UPI app, and the expense is already logged in Monee.

> The opening hook stays as requested. “Spendings” is corrected to “spending” for natural English.
> Every app screen, sheet, scanner, widget and post-payment state must be generated from the repository code — never hand-drawn, never AI-invented UI.

**Production assumptions:** onboarding is complete, Scan & Pay is enabled, Monee is unlocked, the demo ledger is loaded, and the device has at least one UPI app available. The video shows the demo/test flow, not a live bank payment. VO is neutral English; music/SFX are licence-clean; no on-camera presenter.

---

## 1. Creative direction

**Tone:** Calm, confident, direct. Like a good product demo from a small team, not a loud ad. The hook is the only “problem” beat; everything after it is proof.

**Look:** Quiet ink-on-paper.
- Paper `#F5F4F0`, white surfaces `#FFFFFF`, ink `#16191C`, secondary ink `#5B6068`, mint `#4FD8B8`, deep mint `#086B5A`, coral/expense red `#C45A52`.
- Fonts: **Sora** for headings, figures and the wordmark; **Manrope** for body and captions. Both are bundled in `assets/fonts/`.
- Motion: one idea per beat, smooth `cubic-bezier(0.22, 0.61, 0.36, 1)` easing, 200–500ms UI moves, slow ambient mint glow behind paper. No jitter, no hyperactive zooms, no speed-ramp fads.
- Real UI is the hero: give the screen room, keep it sharp, and zoom only to make the important control readable.

**Structure**

| Part | Time | Role |
|---|---:|---|
| Hook | 0.0–3.2s | “Struggling to track your spending?” |
| Reveal | 3.2–6.0s | “Introducing Scan & Pay from Monee.” |
| Widget → scanner | 6.0–11.8s | Home-screen widget opens the scanner directly |
| Scan → review | 11.8–25.0s | Point at QR, review payee/amount/account/category, see balance and shortfall warning |
| Swipe → UPI app | 25.0–32.5s | Glass swipe-to-pay, mint glow, handoff to UPI app, never touches PIN |
| Expense recorded | 32.5–38.0s | Back in Monee: “Payment recorded”, new Activity row |
| App tracking tour | 38.0–53.0s | Home, Activity, Budgets, Insights, widgets |
| Close | 53.0–57.0s | Icon, tagline, free/open-source, version, links |

---

## 2. Voiceover and caption script

The VO is written for a warm, natural English voice at about 155–165 wpm. Read the hook slowly; let the final line breathe. Pause marks are written as `…` and are not spoken.

| Time | Voiceover | On-screen text (burned-in captions) |
|---|---|---|
| 0.0–3.2 | “Are you struggling to track your spending?” | **Struggling to track your spending?** |
| 3.2–6.0 | “Introducing Scan and Pay, direct from Monee.” | **Introducing Scan & Pay from Monee** · *Scan. Pay. Logged.* |
| 6.0–11.8 | “Start from your home screen. Tap the Scan and Pay widget, and the scanner opens.” | **From your home screen, straight to the scanner.** |
| 11.8–16.0 | “Point at any UPI QR. Monee reads the payee and the amount.” | **Point at any UPI QR.** · *Or pick a QR image from your gallery.* |
| 16.0–25.0 | “Review the payee, the locked amount, the account and category in one compact sheet. Monee shows what’s left… and warns you before you’re short.” | **Payee, amount, account, category.** → **See what’s left after payment.** → **Short? Monee warns you first.** |
| 25.0–32.5 | “When you’re ready, swipe to pay. Monee opens your UPI app. It never processes the payment or asks for your PIN.” | **Swipe to pay.** → **Finishes in your UPI app.** → **Monee never asks for your UPI PIN.** |
| 32.5–38.0 | “The moment your UPI app opens, the expense is recorded. If it didn’t go through, edit or remove it in Activity.” | **Recorded when your UPI app opens.** → **Not completed? Edit or remove it in Activity.** |
| 38.0–41.2 | “And the rest of Monee keeps your spending in view.” | **More than payments.** |
| 41.2–43.6 | “Every expense and refund, clearly signed.” | **Expenses in red. Income in mint.** |
| 43.6–46.6 | “Budgets show what’s left, week or month.” | **Budgets that pace with the month.** |
| 46.6–49.8 | “Insights show where it went and what changed.” | **Patterns behind your money.** |
| 49.8–53.0 | “Balances and Scan and Pay, right on your home screen.” | **Widgets for balances and Scan & Pay.** |
| 53.0–57.0 | “Monee. Free and open source on GitHub.” | **Monee.** *The ledger that stays on your phone.* · Free & open source · Android · v1.10.3 |

### Copy rules
- Keep captions to one or two lines, plain sentence case, no exclamation marks.
- Do not say “automatically tracks your bank spending”, “instant payment confirmation”, “connected to your bank”, “AI”, “Play Store”, or “iOS”.
- The accurate line is: **Monee records the expense when your UPI app opens.** It does not verify that the bank completed the payment.
- Monee **never processes the payment and never asks for a UPI PIN**. Say this plainly once and show the app’s own footnote once.
- Avoid “revolutionary”, “game-changing”, “supercharge”, “effortless”, “seamless”. Keep the language human.

---

## 3. Beat-by-beat shot list

### 0.0–3.2 · HOOK — “Struggling to track your spending?”

**Picture**
- Open on a real code-rendered Activity screen (pre-payment demo ledger), already in motion: a short, weighty push-in over the rows `Internet −$45.00`, `Electricity bill −$68.40`, `Car insurance −$78.00` — red minus signs clearly visible.
- At 0.6s a warm paper card slides up over the lower 55% of the screen; Activity dims to about 80%. Text on paper in large Sora:
  **“Struggling to track your spending?”**
- Keep the paper and ambient mint glow visible around the edges. No stock footage, no people, no fake bank feeds.

**Voiceover:** “Are you struggling to track your spending?”
**Sound:** Low music pulse enters at 0.0; soft paper slide at 0.6; a single quiet tick as the question lands at 1.4. No alarm, no negative “fail” buzzer.

---

### 3.2–6.0 · REVEAL — “Introducing Scan & Pay from Monee.”

**Picture**
- Paper card clears and the Activity screen settles away.
- Monee app icon (`assets/icon/icon.png`) lands gently on paper at 3.4s; Sora wordmark **“Monee”** settles beside/below it.
- A mint QR-corner bracket draws around the lockup in four quick strokes, then the lines read:
  **Scan & Pay** (large)
  **Introducing Scan & Pay from Monee**
  *Scan. Pay. Logged.*
- Small tag at bottom: `Android · v1.10.3`.

**Voiceover:** “Introducing Scan and Pay, direct from Monee.”
**Sound:** Icon landing tick/chime at 3.5; light whoosh as QR corners draw at 4.2; music warms up at 5.0.

---

### 6.0–11.8 · START FROM THE HOME SCREEN

**Picture**
- Cut to a clean Android home screen built from the **actual widget layouts and specs** (see §5). Use a warm paper wallpaper and a sparse launcher so the dark widgets stand out. Do not show third-party app logos.
- Show the **1×1 Monee Scan to Pay widget** prominently near the thumb zone. The **3×2 Monee balance widget** is also visible above/behind it. (The 4×3 accounts widget can sit lower or reappear in the final widget beat.)
- 6.7s: a simple touch indicator presses the 1×1 Scan to Pay widget. Widget scales to 0.96, ripple/press highlight, then the widget expands/zooms into the scanner. **No Monee Home tab in between** — the widget opens `ACTION_SCAN_PAY` and lands directly on `ScanPayScreen`.
- Keep the transition short and physical: 350–450ms.
- Lower caption: **“From your home screen, straight to the scanner.”**
- Tiny subline in the home-screen shot: `Monee Scan to Pay · 1 × 1 widget`.

**Voiceover:** “Start from your home screen. Tap the Scan and Pay widget, and the scanner opens.”
**Sound:** Tap click at 6.75; light upward whoosh at 7.15; scanner room tone fades in at 7.6.

**Important:** The widget does not scan in place. It opens the app’s scanner directly. The copy and visuals must show that exact behavior.

---

### 11.8–16.0 · SCAN

**Picture**
- Full-bleed **code-rendered `ScanPayScreen` chrome** over a simple, real-world-style café counter prop: a small printed card reading **“Chai Wala”** and **“Demo UPI QR”** with a deterministic QR generated from this test fixture:
  `upi://pay?pa=chaiwala@okaxis&pn=Chai%20Wala&am=450.00&cu=INR&tr=TR12345&mc=5814`
- Scanner chrome must match `lib/screens/scan_pay_screen.dart` exactly:
  - top-left round close button; top title **“Scan & pay”** / subtitle **“Point at a UPI QR code”**; top-right torch button;
  - centered **246×246** rounded frame, radius 30, 2.5px mint border `#4FD8B8`, soft mint glow;
  - pill under frame: **“Align the QR inside the frame”**;
  - bottom dark stadium button **“Choose from gallery”**;
  - footnote **“Monee never asks for your UPI PIN.”**
- 12.2s: slow 3% push-in so the frame lands around the QR. 13.5s: subtle focus/recognition beat — the QR card becomes crisp, mint frame gets a brief 1-frame brightness pulse (a motion annotation, not new UI), success haptic tick at 14.4s.
- 14.5–16.0s: quick 250ms zoom into the QR, then match-cut to the Confirm payment sheet.
- Caption: **“Point at any UPI QR.”** Small secondary line: *“Or pick a QR image from your gallery.”*

**Voiceover:** “Point at any UPI QR. Monee reads the payee and the amount.”
**Sound:** Camera focus click at 11.9; faint café room tone under music; detection tick at 14.4; soft sheet whoosh at 14.6.

**Truth:** The QR prop is illustrative and labelled “Demo UPI QR”. Never show a real merchant’s QR or a third-party UPI app logo.

---

### 16.0–25.0 · REVIEW THE PAYMENT

This is the hero section. Slow down and let the sheet do the talking. All frames come from the real `ScanPaySheet` widget inside `showGlassSheet(..., scrollable: false)` over the real dimmed Home screen.

**Picture — phase A, shortfall state (16.0–19.3)**
- Sheet slides up over dimmed Home (`January 2027 · Maya’s money this month`). Frame the sheet from its top edge near the upper 20% down to the pinned footer.
- Show the default state captured in `site/screenshots/scan_pay.png` (but with the rupee glyph rendering correctly):
  - **“Confirm payment”**, close button.
  - Ink payee card: mint storefront icon, **“Chai Wala”**, masked UPI ID **`ch•••@okaxis`**, amount **`₹450.00`**, lock icon, **“Amount set by this QR”**.
  - Title field: **“Chai Wala”**.
  - Account header **“Account”** / **“Cash · USD”**; pills: **Cash −$164.27** (selected), **Everyday B… $6,477.97**, **Travel Card −€377.69**.
  - Category header **“Category”** / **“Uncategorized”**; chips: **Food & Dining**, **Groceries**, **Transport**, **Shopping**… (clipped naturally by the horizontal strip; do not redraw).
  - Row: **UPI app · Ask every time** and **Receipt · Add receipt photo**.
  - Conversion line: **“Pays ₹450.00 · records as $5.41 in Cash”**.
  - Coral warning card: **“Not enough money in Cash”** / **“Short by $169.68. Pick another account or add funds first.”**
  - Pinned footer: disabled grey **“Not enough money to pay”** glass capsule with mint arrow thumb; footnote **“Finishes in your UPI app · recorded when it opens”**.
- 16.6–18.2: push in about 6% on the payee card + warning card. Let the coral warning read clearly. Do not linger on the failure; this is a helpful guardrail.

**Voiceover begins at 16.2:** “Review the payee, the locked amount, the account and category in one compact sheet.”

**Picture — phase B, ready state (19.3–25.0)**
- 19.3s: touch indicator taps the **Everyday Bank** pill (`scan-pay-account-acc_bank`). Coral warning clears; balance preview appears. 20.3s: tap **Food & Dining** chip (`scan-pay-category-cat_food`). Header trailing label updates to **Food & Dining**.
- Now hold on the real success-ready sheet:
  - same payee/amount/title;
  - **Everyday Bank** selected with mint ring/check;
  - **Food & Dining** selected;
  - conversion line **“Pays ₹450.00 · records as $5.41 in Everyday Bank”**;
  - compact balance preview **“Balance after payment”** showing the generated remaining balance (**$6,472.56** from $6,477.97 − $5.41 — verify against the actual rendered state);
  - active footer: **“Swipe to pay ₹450.00”** inside the rounded glass capsule, thumb at left with arrow, mint glow at rest.
- Captions sequence:
  - 16.2–19.2: **“Payee, amount, account, category.”**
  - 19.4–22.0: **“See what’s left after payment.”**
  - 22.0–24.8: **“Short? Monee warns you first.”**
- No fake keyboard, no invented success ticker, no extra fields.

**Voiceover continues:** “Monee shows what’s left… and warns you before you’re short.”
**Sound:** Sheet rise whoosh at 16.0; soft low two-note warning at 17.0 (quiet, not a buzzer); two gentle selection ticks at 19.3 and 20.3; tiny glass shimmer at 21.5 as the balance preview lands.

---

### 25.0–32.5 · SWIPE TO PAY → HAND OFF TO UPI APP

**Picture**
- 25.0–26.0: push in to the pinned footer; the sheet remains real and readable above it. Emphasize the glass capsule: layered rounded pill, translucent fill, mint arrow thumb, ambient mint glow.
- 26.0–28.6: drag the thumb from left to right across the full track using **actual `_SwipeToPay` animation frames** (or capture frames at 0%, 35%, 70%, 90%, 100%). The capsule fill follows the thumb, the mint glow builds with drag progress, and the label reads **“Swipe to pay ₹450.00”**. No springy cartoon overshoot.
- 28.7s: release at 100%. The pill snaps into loading state: **“Opening UPI app…”** with the spinner; mint glow holds at full.
- 29.0–31.0: hold briefly on the loading state plus the app’s own footnote **“Finishes in your UPI app · recorded when it opens”**. Overlay a clean paper transition card (not a fake UPI screen):
  **“Handing off to your UPI app”**
  **“Monee never processes the payment or asks for your UPI PIN.”**
- 31.0–32.5: the handoff card dissolves into the returning Monee screen (next beat).
- Captions sequence:
  - 25.2–28.6: **“Swipe to pay.”**
  - 28.8–31.0: **“Finishes in your UPI app.”**
  - 31.0–32.6: **“Monee never asks for your UPI PIN.”**

**Voiceover:** “When you’re ready, swipe to pay. Monee opens your UPI app. It never processes the payment or asks for your PIN.”
**Sound:** Airy rising tone from 26.0–28.6 that tracks the glow; clean release click at 28.7; low haptic thump; short handoff whoosh at 30.6; no generic cash-register sound.

**Do not show:** Google Pay, PhonePe, Paytm, bank logos, a fake UPI PIN screen, or an invented “Payment successful” screen from another app. The truthful handoff is the Monee loading state → neutral card → Monee’s recorded state.

---

### 32.5–38.0 · THE EXPENSE IS ALREADY RECORDED

**Picture**
- 32.5–34.2: back on the real Home screen, post-payment state, with the real snackbar **“Payment recorded”** visible near the bottom (above the dock). The total balance has moved from `$5,903.17` to the real post-payment value (**$5,897.76** with the demo ledger); Everyday Bank has moved from `$6,477.97` to **$6,472.56**. Capture this from code after the payment is actually recorded — do not animate digits independently of the real post-payment state.
- 34.2–36.0: hard cut to real Activity post-payment. The new top row is **“Chai Wala”** with subtitle **“Food & Dining · Everyday Bank”** and amount **“−$5.41”** in coral/red. Add a 1px mint annotation ring and a soft pulse around that row (annotation only, not app chrome).
- 36.0–38.0: hold on Activity with the new row, red expenses and mint income visible; caption updates. Optionally a small callout: **“Title, category, account and UPI note saved.”** Do not show an invented “payment verified” badge.
- Caption sequence:
  - 32.7–35.4: **“Recorded when your UPI app opens.”**
  - 35.4–38.0: **“Not completed? Edit or remove it in Activity.”**

**Voiceover:** “The moment your UPI app opens, the expense is recorded. If it didn’t go through, edit or remove it in Activity.”
**Sound:** Small success chime at 32.7 (soft, warm, not a casino ding); row tick at 34.5; music opens up slightly into the tracking section.

**Continuity lock:** From 32.5 onward, every screen must show the same post-payment ledger: total `$5,897.76`, Everyday Bank `$6,472.56`, new `Chai Wala −$5.41` entry, Food & Dining selected. Re-capture Home, Activity, Budgets and Insights from that same in-memory `AppState` session. Do not mix pre-payment screenshots into the post-payment section.

---

### 38.0–41.2 · THE REST OF MONEE

**Picture**
- Continue on the post-payment Home screen. Start framed on the deep-ink balance card, then ease down/pan to the account strip and **Safe to spend** card. Keep motion slow and readable; do not scroll past Safe to spend.
- Small top-left section marker (annotation): **“Home”**. Caption: **“More than payments.”**
- Show real values as generated by code: total `$5,897.76`, `Spending 57% lower than last month`, `Income $3.2K`, `Expenses $1.13K`, account strip, Safe to spend.

**Voiceover:** “And the rest of Monee keeps your spending in view.”
**Sound:** Music transitions into its second, slightly brighter phrase; soft pan whoosh at 38.2.

---

### 41.2–43.6 · ACTIVITY — EXPENSES IN RED, INCOME IN MINT

**Picture**
- Real post-payment Activity screen. Start on the top summary (`Income $10.4K`, `Expenses $7.45K`, `Net $2.99K` — values must match the generated post-payment screen) and the filter chips, then settle on the new **Chai Wala −$5.41** row and nearby expense rows.
- Let the red minus signs and mint income numbers be clearly visible. No extra recolor; the app’s real `context.colors.error` / `context.colors.primary` amounts are the story.
- Caption: **“Expenses in red. Income in mint.”**

**Voiceover:** “Every expense and refund, clearly signed.”
**Sound:** Crisp cut tick.

---

### 43.6–46.6 · BUDGETS

**Picture**
- Real post-payment Budgets screen (regenerated after the Chai Wala payment so the Food & Dining amount is consistent). Start on **“Budgets · 3 active”**, All budgets card, then push in on **Monthly Essentials** with its progress bar and remaining amount. Hold on the real generated figures — do not type over numbers.
- Caption: **“Budgets that pace with the month.”**

**Voiceover:** “Budgets show what’s left, week or month.”
**Sound:** Soft tick; subtle bar shimmer if the progress bar animates in from its captured state.

---

### 46.6–49.8 · INSIGHTS

**Picture**
- Real post-payment Insights screen:
  - 46.6–48.2: top view — `Insights`, `Month`, `January 2027`, `Current month`, `Income $3.2K`, `Spending $1.13K`, `Net $2.07K`, callout **“Spending is 57% lower than the previous month.”**, and the **Cash flow** line chart.
  - 48.2–49.8: quick internal cut/pan down to the **“Where money went”** donut section captured from the same screen (generate an extra code-driven capture by scrolling the real screen). Let the donut and legend read for half a second.
- Caption: **“Patterns behind your money.”**

**Voiceover:** “Insights show where it went and what changed.”
**Sound:** Airy chart shimmer; cut tick.

---

### 49.8–53.0 · WIDGETS

**Picture**
- Cut back to the code-built Android home screen with all three real Monee widgets in the post-payment state:
  - **3×2 balance widget** — dark `#16191C` card, `Total balance`, `$5,897.76`, `Safe to spend $… / day` (use the exact `buildWidgetPayload` subtitle; never guess it), small scan button and + button;
  - **4×3 accounts widget** — `Accounts`, rows `Cash −$164.27`, `Everyday Bank $6,472.56`, `Travel Card −€377.69` (or the exact payload values), colored dots, + button;
  - **1×1 Scan to Pay widget** — transparent root, 52dp dark glass tile with a mint 3D QR card, scan beam and pointer, with `Scan to Pay` below the tile like a launcher icon label.
- 50.7s: touch indicator taps the small **scan icon inside the balance widget**; a quick mint ripple confirms it also opens the scanner directly. Do not cut away to the scanner — the earlier beat already showed the destination. Hold on the trio.
- Caption: **“Widgets for balances and Scan & Pay.”**
- Tiny subline: *“1 × 1 Scan to Pay widget · 3 × 2 balance widget · accounts widget”* only if it fits cleanly; otherwise omit.

**Voiceover:** “Balances and Scan and Pay, right on your home screen.”
**Sound:** Widget tap tick at 50.9; warm music resolve begins.

---

### 53.0–57.0 · CLOSE

**Picture**
- 53.0–53.4: dip to deep-ink `#16191C` through a soft mint wipe.
- Centered composition:
  - Monee app icon (`site/icon.png` / `assets/icon/icon.png`, unchanged);
  - Sora wordmark **“Monee”**;
  - tagline **“The ledger that stays on your phone.”**;
  - small line **“Free & open source · Android · v1.10.3”**;
  - links: **`github.com/Zerotracex-Stuff/monee`** and **`zerotracex-stuff.github.io/monee`**;
  - optional small QR code to `https://zerotracex-stuff.github.io/monee/` on the right, generated deterministically.
- Hold at least 2 full seconds after the last text lands (56.0–57.0). Fade to paper on the final 200ms or end cleanly on ink; no abrupt cut.

**Voiceover:** “Monee. Free and open source on GitHub.”
**Sound:** Soft final chime at 53.4; music tail resolves and fades by 56.9.

---

## 4. Code-generated screen manifest

**Rule:** App UI comes only from the real Flutter widgets or the real Android widget XML specs. No AI image generation for app screens, no designer redraws, no invented panels. Only non-UI props (paper texture, café counter, launcher wallpaper, neutral touch indicator) may be drawn/rendered separately.

### 4.1 Code-generated capture list

Suggested source: add `tool/launch_video_frames_test.dart` (copy the boot logic from `tool/screenshots_test.dart`: FFI SQLite, `AppState.loadDemoData()`, fake path provider, Sora + Manrope + MaterialIcons fonts, `RepaintBoundary` capture). Capture logical 390×844 at 3× pixel ratio (1170×2532) for crisp downscaling; keep all frames from one deterministic run.

| File | How to generate | Must match |
|---|---|---|
| `activity_pre.png` | Real `MoneeShell(initialIndex: 1)` after `loadDemoData()` | Hook screen; red expense rows |
| `homescreen_pre.png` | Launcher scene built from `widget_monee.xml`, `widget_scan_pay.xml`, `widget_accounts.xml` + real `buildWidgetPayload(_state)` | 1×1 Scan to Pay + 3×2 balance widgets |
| `scanner.png` | Actual `ScanPayScreen` chrome over the café prop + Chai Wala demo QR. If the camera plugin cannot render in a widget test, extract the existing scanner overlay into a pure widget and render that; do not clone it by hand. | Title, subtitle, 246 frame, hint, gallery button, PIN footnote |
| `sheet_shortfall.png` | Real `ScanPaySheet` in `showGlassSheet(..., scrollable: false)` with request `parseUpiQr('upi://pay?pa=chaiwala@okaxis&pn=Chai%20Wala&am=450.00&cu=INR&tr=TR12345&mc=5814')`; default Cash selection. Capture seeded demo state. | Warning card, disabled swipe, payee/amount fields |
| `sheet_ready.png` | Same real sheet after tapping account `Key('scan-pay-account-acc_bank')` and category `Key('scan-pay-category-cat_food')` | Selected account/chip, conversion line, `Balance after payment`, enabled `Swipe to pay ₹450.00` |
| `swipe_00.png` … `swipe_90.png`, `swipe_loading.png` | Same real sheet; drag the swipe control through progress states, or capture frames while `tester.drag` / `tester.startGesture` holds the thumb; trigger with `payHandler: (_) async => true` to reach loading and actual `_record()` | Real `_SwipeToPay` glow/fill/thumb; `Opening UPI app…` |
| `home_payment_recorded.png` | After the sheet closes, real Home screen with `Payment recorded` snackbar visible; regenerate from the mutated state | Total `$5,897.76`, Everyday Bank `$6,472.56` (verify) |
| `activity_after.png` | Real Activity tab from the same mutated state | New top row `Chai Wala`, `Food & Dining · Everyday Bank`, `−$5.41` red |
| `budgets_after.png` | Real Budgets tab from the same mutated state | Updated Food & Dining spend, all budgets consistent |
| `insights_after_top.png` | Real Insights tab from the same mutated state | Header, stats, cash-flow chart |
| `insights_after_where.png` | Same real Insights tab scrolled to `Where money went` | Donut/legend |
| `homescreen_post.png` | Launcher scene again with `buildWidgetPayload(_state)` after payment | Updated balances, same wording |
| `close.png` (optional) | Code-drawn end card with real icon and fonts | Icon, wordmark, tagline, links |

### 4.2 Exact flow and state facts

**Fixture:** Demo ledger `loadDemoData()` — persona **Maya**, base currency USD, month header **January 2027**, total **$5,903.17** before payment. Use only the demo data in `lib/data/app_state.dart`; never invent or hand-type extra transactions.

**UPI fixture:** `chaiwala@okaxis`, payee name **Chai Wala**, fixed amount **₹450.00**, note/title **Chai Wala**, reference `TR12345`, category **Food & Dining**, account **Everyday Bank**.

**Conversion:** `₹450.00` → **$5.41** in the USD ledger (`kFallbackRates['INR'] = 83.2`; `450 / 83.2 = 5.408…` rounded to `$5.41`). Post-payment Everyday Bank balance: `$6,477.97 − $5.41 = $6,472.56`; post-payment total in the demo ledger: `$5,903.17 − $5.41 = $5,897.76`. Use the app-computed values in the final captures and keep every post-payment screen from the same run.

**What `_record()` writes (for tracking continuity):**
- title: `Chai Wala`
- amount: `-5.41` USD, expense, paid
- account: `Everyday Bank`
- category: `Food & Dining`
- note: starts with `Paid ₹450.00 to Chai Wala (chaiwala@okaxis) via UPI`, includes `Ref TR12345` and the note if different from the title.
- The snackbar shown after the sheet closes: **`Payment recorded`**.

**Do not claim:** that Monee confirmed the payment with the bank; that it processed the payment; that it stores or asks for a UPI PIN. The scanner footnote is exact: **“Monee never asks for your UPI PIN.”** The sheet footnote is exact: **“Finishes in your UPI app · recorded when it opens.”**

### 4.3 Rupee glyph — mandatory fix before capture

The existing `site/screenshots/scan_pay.png` currently renders `₹` as a missing-glyph box because the test harness loads only Sora/Manrope and has no fallback for U+20B9. That is not acceptable in the video.

Before rendering final frames:
- load a licence-clean font containing `₹` as a fallback in the capture harness (for example Noto Sans Regular), and verify every occurrence of `₹` renders as `₹` in the payee card, conversion line, shortfall warning, and swipe label; **or**
- render the scanner/sheet frames from a real Android device/emulator if that is easier — but still prefer the deterministic Flutter capture pipeline.

QA gate: extract a still at 16.2s, 17.8s, 21.5s and 26.8s and zoom to 200%; zero tofu boxes anywhere.

---

## 5. Home-screen widget fidelity spec

These are real Android widgets (`RemoteViews`), not Flutter. Generate the launcher scene from the actual XML/drawable values below; do not redesign them. Values shown on the widgets must come from `buildWidgetPayload(state)` — never hardcode a wrong subtitle or balance.

### 5.1 1×1 Monee Scan to Pay widget
Source: `android/app/src/main/res/layout/widget_scan_pay.xml`, `xml/monee_scan_pay_widget_info.xml`, `drawable-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/widget_scan_pay_art.png`, `values/strings.xml`.

- Size: **1×1 cell**, `minWidth/minHeight=40dp`, `targetCellWidth/Height=1`, `resizeMode=none`.
- Background: **transparent** — no dark outer card. Content is centered in a vertical stack with no root padding.
- Widget artwork: **52×52dp** bitmap tile (52/78/104/156/208px across the density buckets), exported from the approved Scan to Pay widget preview. It is a dark translucent rounded square with a thin glass rim, a mint 3D glass QR card at a slight angle, a horizontal scan beam and a mint 3D pointer — the graphic fills the whole tile.
- Label: **“Scan to Pay”**, `#F4F8F6`, **10sp `sans-serif-medium`**, letterSpacing `-0.02`, max 1 line, centered, 4dp **below the tile** with a soft dark shadow so it stays readable over wallpapers. The name sits below the icon, never inside the tile.
- Widget picker name: **“Monee Scan to Pay”**.
- Tap behavior to demonstrate: ripple/press → `MainActivity.ACTION_SCAN_PAY` → **scanner opens directly**.

### 5.2 3×2 Monee balance widget
Source: `widget_monee.xml`, `xml/monee_widget_info.xml`.

- Size: **3×2 cells**, `minWidth=180dp`, `minHeight=90dp`; background `#16191C`, radius **22dp**, padding **16dp**.
- Header row: 20dp mark + `Total balance` (`#F5F3EE` at 70%, 12sp) + two 30dp circular buttons (`#334FD8B8`) for scan and plus. Padding/gaps: 7dp after mark, 6dp between buttons.
- Balance: `#F5F3EE`, **24sp bold**; from payload, e.g. `$5,903.17` before payment / `$5,897.76` after.
- Subtitle: `#F5F3EE` at 60%, 11sp; from payload (`Safe to spend $… / day` when budgets exist and amounts are visible, otherwise `Tap to add a transaction` — use the actual string produced by `buildWidgetPayload`).
- Tap behaviors: body opens app; small scan button → scanner directly; plus → quick add. Show at least the scan button as a second direct route to the scanner in the final widget beat.

### 5.3 4×3 Monee accounts widget
Source: `widget_accounts.xml`, `xml/monee_accounts_widget_info.xml`.

- Size: **4×3 cells**, `minWidth=250dp`, `minHeight=130dp`; background `#16191C`, radius **22dp**, padding **14dp**.
- Header: 18dp mark + `Accounts` (12sp, 70% `#F5F3EE`) + 26dp plus button (`#334FD8B8`).
- Rows: 8dp colored dot (`account.color`) + name (12sp, 85% `#F5F3EE`) + bold balance (12sp, `#F5F3EE`), 4dp vertical padding. Demo accounts: Cash, Everyday Bank, Travel Card.
- Pre-payment values from the captured screenshot: `Cash −$164.27`, `Everyday Bank $6,477.97`, `Travel Card −€377.69`; after payment, Everyday Bank becomes `$6,472.56` (verify from payload).

### 5.4 Launcher scene honesty
- Use a clean Android-style launcher: status bar, 5-column grid, dock, warm paper wallpaper, a small set of **generic line-glyph** app icons or leave it mostly empty. No Google/PhonePe/Paytm/bank/Instagram/etc. logos.
- Keep the 1×1 widget truly 1×1 and the 3×2/4×3 widgets at their real proportions.
- Show a simple white/ink touch indicator (small dot with a soft ring), not a photoreal hand.
- If an Android emulator/home-screen capture is available, use the actual widgets and APK; otherwise the code-built launcher scene from these exact specs is acceptable and must be called out in the final report.

---

## 6. Screen-by-screen fact sheet for QA

Use this to verify the generated captures and captions.

**Scanner (`lib/screens/scan_pay_screen.dart`)**
- Title: `Scan & pay`; subtitle: `Point at a UPI QR code`.
- Frame: 246×246, radius 30, mint `#4FD8B8` 2.5px border, soft mint glow.
- Hint: `Align the QR inside the frame`; gallery button: `Choose from gallery`; footnote: `Monee never asks for your UPI PIN.`
- Invalid/non-UPI QR handling exists (`Not a UPI payment QR`) but is not needed in this video.

**Review sheet (`lib/screens/scan_pay_flow.dart`)**
- Header: `Confirm payment`; payee: `Chai Wala`, `ch•••@okaxis`; amount: `₹450.00`; sublabel: `Amount set by this QR`; title field: `Chai Wala`.
- Account section: `Account`; pills: Cash −$164.27, Everyday Bank $6,477.97, Travel Card −€377.69 (actual pill text may ellipsize to `Everyday B…` on 112px pills — keep the real rendering, do not widen it).
- Category section: `Category`; chips: Food & Dining, Groceries, Transport, Shopping…; selected category becomes `Food & Dining`.
- Side-by-side rows: `UPI app / Ask every time`, `Receipt / Add receipt photo`.
- Conversion line: `Pays ₹450.00 · records as $5.41 in Everyday Bank`.
- Shortfall state: `Not enough money in Cash` / `Short by $169.68. Pick another account or add funds first.` / disabled `Not enough money to pay`.
- Ready state: `Balance after payment` (amount from code), footer `Swipe to pay ₹450.00`, footnote `Finishes in your UPI app · recorded when it opens`.

**Home**
- Header: `January 2027`, `Maya’s money this month`.
- Hero: `Total balance`, `$5,903.17` pre-payment / `$5,897.76` post-payment; `Spending 57% lower than last month`; `Income $3.2K`; `Expenses $1.13K`.
- Account strip: Cash −$164.27, Everyday Bank $6,477.97, Travel Card −€377.69.
- Cards: `Net this month` → `$2.07K` / `65% of income kept`; `Accounts` → `3` / `Active accounts`; `Safe to spend` → `Each budget’s pace for its own period` (value generated from code).
- Top-right action buttons include the QR scanner icon (tooltip `Scan & pay`), Customize Home, Settings.

**Activity**
- Title `Activity`, `137 transactions` (pre-payment) and the generated post-payment count/amounts.
- Filter chips: All, Expenses, Income, Special, Unpaid.
- Summary: Income/Expenses/Net from the generated state.
- Expenses are red with a minus; income is mint. Unpaid entries are grey with an amber dot; do not show unpaid as red.
- New entry: `Chai Wala`, `Food & Dining · Everyday Bank`, `−$5.41`, red, with UPI note in transaction detail if shown.

**Budgets**
- `Budgets`, `3 active`; `All budgets` / `Combined position this period`; `Monthly Essentials` and `Guilt-free Fun` cards; pin icons; category chips; `Tap to open →`.
- Re-capture after payment so spent/left values match the new Chai Wala entry. Do not use old pre-payment budget values next to the post-payment Activity row.

**Insights**
- `Insights`, `Patterns behind your money`; segmented control `Week / Month / Quarter / Year` with `Month` selected; `January 2027 / Current month`.
- Summary: `Income $3.2K`, `Spending $1.13K`, `Net $2.07K`; callout `Spending is 57% lower than the previous month.`
- Sections: `Cash flow`, `Where money went`; generate a second capture scrolled down to the donut if the script needs it.

**Version / links**
- `v1.10.3`; repo `github.com/Zerotracex-Stuff/monee`; site `zerotracex-stuff.github.io/monee`.
- Android only; free and open source (MIT).

---

## 7. Audio cue sheet

**Music**
- Licence-clean instrumental only: warm minimal synth/keys with a soft pulse, about 90–94 BPM. No vocals, no recognisable samples, no copyrighted tracks. If no cleared track exists, synthesize a simple pad + pulse bed and document it.
- Arrangement: sparse pulse 0–6s → gentle lift 6–16s → warm/steady during sheet review 16–25s → tension/rise under swipe 25–29s → release + warm success 29–34s → brighter tracking montage 38–50s → resolve 50–57s.
- Duck the bed about 8–10 dB under VO.

**Sound effects (subtle, quiet — peaks around −18 to −24 dBFS)**
| Time | Cue |
|---|---|
| 0.0 | Low ambient pulse begins |
| 0.6 | Paper slide / soft thud |
| 1.4 | Text tick |
| 3.5 | Monee icon land tick + light chime |
| 4.2 | QR-corner draw shimmer |
| 6.75 | Widget tap click |
| 7.15 | Upward whoosh to scanner |
| 11.9 | Camera focus click |
| 14.4 | Scan detected tick/haptic |
| 14.6 | Sheet slide-up whoosh |
| 17.0 | Low two-note shortfall cue |
| 19.3 / 20.3 | Account / category selection ticks |
| 21.5 | Balance-preview glass shimmer |
| 26.0–28.6 | Rising airy swell tracking swipe glow |
| 28.7 | Release click + low haptic thump |
| 30.6 | Handoff whoosh |
| 32.7 | Warm success chime |
| 34.5 | Activity row tick |
| 38.2 | Soft pan whoosh |
| 41.2 / 43.6 / 46.6 / 49.8 | Montage cut ticks |
| 50.9 | Widget scan-button tap tick |
| 53.4 | Final soft chime |
| 56.9 | Music tail ends |

**Mix target**
- Integrated loudness around **−14 LUFS**; true peak under **−1 dBTP**.
- Clear VO above bed; no clipping, no dead air, no abrupt music cut.
- Leave 0.3s head/tail on the final master; trim to exactly 57.0s or 57.5s and state the final duration.

---

## 8. Captions and safe areas

- 1080×1920 canvas. Keep critical content inside side margins of **90px**, top **200px**, bottom **320px** (platform UI overlays).
- Put captions in a single bottom block around y = 1320–1520, above the 320px bottom zone; max 2 lines, 42–48px Sora/Manrope semibold, white on a soft ink scrim or ink on paper depending on scene.
- Keep the phone/screen key UI (payee card, warning, balance preview, swipe control) inside the upper 80% of the frame; the pinned footer should sit above the caption block.
- Burned captions must match the VO word-for-word except for the tiny label differences noted; punctuation such as `&` vs “and” is fine when reading naturally.
- Also deliver a clean `monee-scan-pay-launch.srt` with the VTT-safe timings from the table if a caption-free master is produced.

---

## 9. Production pipeline (when rendering the video)

1. **Capture real screens first.** Run `flutter test tool/launch_video_frames_test.dart`; save PNGs under `launch-video/src/frames/` or similar. Confirm the rupee glyph fallback works before going further.
2. **Build launcher scenes from code.** Generate the Android home-screen scene from the XML specs and `buildWidgetPayload` values (HTML/CSS/JS, Flutter, or a real emulator capture). No third-party logos.
3. **Compose the 9:16 timeline deterministically.** Use an HTML/CSS/JS timeline with a fixed 1080×1920 stage and frame-indexed `render(t)`, or equivalent; capture at 30fps. Do not rely on real-time screen recording.
4. **Add captions, VO, music/SFX.** Mix and master to target loudness.
5. **Encode.** 1080×1920, 30fps, H.264 High, yuv420p, CRF 16–18, AAC 192kbps 48kHz stereo, `+faststart`; keep master under a sensible size for upload.
6. **Extract the poster.** 1080×1920 poster with the icon, wordmark, tagline and either the sheet or widget scene.
7. **QA and report.** List every generated frame, exact values, audio source/licence, and any deviations.

**Optional 30-second cutdown:** keep beats 0–5 (hook through recorded), compress review to shortfall → ready, keep 3-second montage (Activity, Budgets, Insights, widgets) and close. Do not add new claims.

---

## 10. QA checklist (do not ship until every line passes)

- [ ] Every app screen is rendered from the repo code or exact native widget XML; no invented UI, no AI-generated app screens, no redrawn icons.
- [ ] The 1×1 Scan to Pay widget opens the scanner **directly**, with the actual widget layout, artwork and label.
- [ ] The sheet shows the real shortfall state, then the real ready state with `Food & Dining` and `Everyday Bank` selected.
- [ ] The swipe control is the real rounded glass capsule with mint glow that builds during the drag; the loading state reads `Opening UPI app…`.
- [ ] No third-party UPI app UI or logo appears; no fake “Payment successful” screen from another app.
- [ ] The post-payment Home, Activity, Budgets and Insights all come from the **same** mutated ledger state; totals and Everyday Bank balance are consistent (`$5,903.17 → $5,897.76`, `$6,477.97 → $6,472.56`, new `Chai Wala −$5.41`).
- [ ] The `₹` glyph renders correctly everywhere; zero tofu boxes at 200% zoom.
- [ ] Expenses are red with minus signs; income is mint; unpaid entries are grey/amber, not red.
- [ ] No clipped payee card, warning, footer, widget label or caption; captions stay inside the 90/200/320 safe zone.
- [ ] The opening line matches the approved hook and the final line reads `Free & open source · Android · v1.10.3`.
- [ ] No claims about bank confirmation, payment processing, PIN handling, iOS, Play Store, cloud sync, bank connection, AI, subscriptions, user counts or awards.
- [ ] Audio: VO clear and natural, bed ducked, no clipping, integrated loudness ≈ −14 LUFS, true peak < −1 dBTP.
- [ ] Final duration 57.0s (±0.5s), exact specs 1080×1920 / 30fps / H.264 / AAC; extract stills at every cut and review them; watch start to finish.

---

## 11. Final report template (for the video agent)

- Deliverable path(s) and specs (resolution, fps, duration, codecs, size).
- One-command re-render instruction.
- Frame manifest: file → code-generated source (widget/test/launcher scene) → verified values.
- Which shots are real Flutter captures, which are native-widget scenes, which are non-UI props.
- Audio sources and licences; loudness measurement.
- Rupee-glyph fix and verification result.
- Any deviation from this brief or anything that could not be verified.
