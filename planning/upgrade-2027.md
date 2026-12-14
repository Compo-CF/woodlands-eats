# S-Tier Eats: 2027 upgrade roadmap

Written 2026-12-14 from an audit of `v3.0` (iOS 3.1.1 (206) live; 3.2 Visual Refresh build 204 on TestFlight, never shipped) and the Android twin `Compo-CF/s-tier-eats-android` `main` (Play production 1.5.1, vc16).

Sizes: **S** is under half a day, **M** is 1-2 days, **L** is 3 days or more, or needs new signing, backend or store setup.

## 1. Audit: where the app stands

**What works (keep it):** the core loop is tight. You tap a letter and the restaurant is ranked. There are no stars and no text box. Community consensus is one doc per restaurant. The Everyone / Foodie Pros / Friends boards, Night Out picker, share cards, lists, Taste Match, the Best of 2026 and Date Night seasonal boards, onboarding with an EULA gate and moderation tooling are all built. All 7 written reviews are 5 stars, and they praise the same three things: honest rankings, discovering forgotten spots, and search that is easy to use.

| Area | Finding | Severity |
|---|---|---|
| **Catalog freshness** | `RestaurantStore` fetches `https://compo-cf.github.io/woodlands-eats/Restaurants.json` on every launch to get catalog updates without a release, but that URL **404s** (`docs/Restaurants.json` was never published on `main`). Every catalog fix since 1.x has needed an App Store release, and Android has no remote catalog at all. The last cleanup was 2026-10-23 (4,703 spots); there has been no new-openings pass since. | High |
| **Catalog safety** | If the remote fetch ever works, the app takes *any* non-empty decoded file, so a truncated or bad file would replace 4,703 spots with whatever arrived. | High (once the channel is on) |
| **Ratings volume** | 4.92 from only 12 ratings. The native prompt fires **once per install, ever** (`hasSeenReviewPrompt.v1.5`), and only after the Critic rank (15 ranks). Most users never reach it, and nobody who did will be asked again. The last written review was 2026-07-09. | High (store conversion) |
| **Accessibility** | VoiceOver reads the tier picker as bare letters ("S", "A"…) with no meaning and no selected state. Tier badges are the same. Tapping a tier gives no haptic. `Font.grotesk` fixed sizes don't scale with Dynamic Type (fine for badges, wrong for body text). There are 60 `.font(.system(size:))` call sites. | Medium |
| **Search** | Matches names and cuisines only. It is accent- and punctuation-sensitive ("chuys" misses "Chuy's", "pho" misses "Phở"), and it ignores signature dishes ("brisket", "kolache") and areas ("tomball"). Android's search also matches area. | Medium |
| **New openings** | There is a CloudKit push for admin-approved suggestions, but no "what's new" surface. Plan step A2 (catalog-diff nudge) in `docs/3.1-notifications-plan.md` was never built, though `NotificationScheduler.Route.newSpots` already exists. | Medium (frequency) |
| **Restaurant data** | No hours, no photos except user dish photos in CloudKit, no "open now". Maps, call, website, reserve and order exist and are shown only when the data supports them. | Medium (L to fix: needs a paid Places pass) |
| **Empty, error and offline states** | `ContentUnavailableView` covers lists, boards, Near Me and friends. Writes are local-first with fire-and-forget cloud mirrors, so the app works offline. There is no "you're offline" hint on boards, which just show the cache. | Low |
| **Design consistency** | 3.2 Visual Refresh tokens (AppBackground/Card*/Text*, Tier colorsets, F = grey) are applied to 5 tabs' canvases. List rows are not yet cards. Light and dark mode have not been checked on a device. | Low (pending device check) |
| **Platform capabilities** | No widgets, no App Intents/Siri/Shortcuts, no Spotlight, no rich link previews on the github.io tier/list pages, no test target (iOS or Android). | Medium |
| **Monetization** | Plus subscription ($2.99/$19.99), ads on Map + Browse only, tips. Affiliate layer is a passthrough until Impact approves. Rule: no restaurant-side money, ever. | n/a |
| **Store listing** | 3.0 screenshots predate the Visual Refresh. Subtitle is "Rank every restaurant, S–F". Two In-App Events (Best of 2026, Date Night) are approved. | Low |
| **Android gap** | Missing: Best of 2026 board, Date Night board, Night Out reminder, Visual Refresh, tier distribution bar, App Links `assetlinks.json`. Never verified on a device. | Medium |

## 2. Roadmap

### P0: quick professionalism fixes (all go into 3.2)
| # | Item | Size | Notes |
|---|---|---|---|
| Q1 | **Turn on the live catalog channel.** Publish `docs/Restaurants.json` to `main` (Pages). Add a sanity guard in the app: reject a remote catalog with fewer than 90% of the bundled count, or one that fails to decode. | S | Catalog fixes and new spots then ship without an App Store release. Old app versions read the same file in the same format. |
| Q2 | **Review prompt to the house 5.6.3 rule.** 2nd+ launch, 2+ days since first open, 5+ ranks, asked at a happy moment (rank-up celebration dismissed), at most once per app version, 120-day floor, never after a purchase. | S | Pure `ReviewGate` with tests. |
| Q3 | **Accessibility pass on the core loop.** VoiceOver labels on tier picker and badges ("S tier, Elite"), selected trait and hint, haptic on tier set or clear. | S | |
| Q4 | **Forgiving search.** Accent-, case- and punctuation-insensitive. Matches name, cuisine, signature dish, area and street. Multi-word queries need every word to match. | S | Pure `SearchMatcher` with tests. Port to Android. |
| Q5 | **3.2 Visual Refresh** (already built). Ships once Anthony device-checks light and dark mode. | done | Floating-card list rows are a 3.3 follow-up. |
| Q6 | **Unit test target** (`WoodlandsEatsTests`) plus an `ios-test` CI workflow on `v3.*` pushes. | S | The app had zero tests. |

### P1: meaningful features
| # | Item | Size | Pick |
|---|---|---|---|
| F1 | **New in Town.** Diff the catalog against the IDs the user has already seen (first run seeds silently). Show a "New in Town" shelf on Browse (newest first, 30-day window) with a `stier://new` deep link, plus a local notification the next day at 11:30 when new spots land (toggle in Profile). Rides Q1, so adding spots to the JSON on `main` produces the alert. | M | **3.2** |
| F2 | **Siri and Shortcuts (App Intents).** "Where should we eat?" opens Plan a Night Out. "Show my tiers", "What's new in town" and "Find a restaurant <name>" open the restaurant. App Shortcuts appear in Spotlight and the Shortcuts app with no setup. | M | **3.2** |
| F3 | **Home Screen widgets.** "Tonight's Pick" (from S/A tiers) and "My S-Tier" (top 4 with tier chips), small and medium sizes. Needs a widget extension, App Group, second bundle ID and a CI profile. | L | 3.3 |
| F4 | **Hours and "open now".** Paid Google Places pass (hours + `businessStatus`) into the catalog, served through Q1. Adds an "Open now" filter and Night Out awareness. **Needs Anthony's OK (Places API spend).** | L | 3.3 |
| F5 | **Rich link previews.** Static OG tags plus a per-user preview image for `/tier/<id>` and `/list/<id>` on github.io (a Pages build step renders cards from Firestore public data). | M | 3.3 |
| F6 | **Seasonal board engine.** Generalize Best of 2026 and Date Night into data-driven `Season` configs (JSON on Pages), so a new seasonal board (Patio Season, Crawfish Season, Holiday Brunch) needs no build. Pairs with In-App Events. | M | 3.3 |
| F7 | **Weekly "rank where you ate" (A3) and lapsed nudge (A4).** | S each | 3.3 |
| F8 | **Friend-activity push (Phase B: FCM + Cloud Functions).** Needs the Firebase Blaze plan, which is **spend, so Anthony's OK**. | L | later |

### P2: capability and parity
| # | Item | Size |
|---|---|---|
| C1 | Android parity for 3.2: forgiving search, New in Town (remote catalog plus diff), review gate. Then Best of / Date Night boards, Night Out reminder, Visual Refresh palette, distribution bar. | M per batch |
| C2 | Android App Links: `assetlinks.json` in `Compo-CF/compo-cf.github.io/.well-known/` with the Play signing SHA-256. | S |
| C3 | Android device verification on the Pixel 7a (checklist in the Android repo `docs/`). | S, needs Anthony's device |
| C4 | Spotlight indexing of ranked restaurants (CoreSpotlight). | S |
| C5 | Dynamic Type sweep: replace fixed `.system(size:)` body text with text styles; test at AX5. | M |
| C6 | Offline banner on boards ("Showing saved rankings") when the Firestore read fails. | S |
| C7 | Store refresh: new screenshots from the Visual Refresh, mention Siri/New in Town in the description, In-App Event for "New in Town" monthly. | M (store), needs Anthony's approval to submit |

## 3. 3.2 scope (decided 2026-12-14)
**3.2 = Visual Refresh (built) + Q1-Q4 + Q6 + F1 New in Town + F2 Siri & Shortcuts.**
Branch `v3.2` (cut from `v3.0` @ 39cdb02, so it keeps the Best of 2026 and Date Night boards). TestFlight via `gh workflow run ios-release.yml -R Compo-CF/woodlands-eats --ref v3.2 -f upload=yes`.

Why this cut: every item ships without new signing, backend, spend or Firestore schema changes. New in Town and the review gate are local, and the catalog is a static file, so **iOS and Android share nothing new in Firestore.** Together they hit the three weakest numbers: freshness (catalog channel plus New in Town), frequency (new-spot nudge plus Siri entry points) and store conversion (ratings volume). Widgets (F3) are the headline for 3.3, because they need a new bundle ID, App Group and CI profile, and should ride a release Anthony can device-test.

Firestore and rules: **no changes in 3.2.** The remote catalog is a static Pages file, so Android keeps reading its bundled `assets/restaurants.json` until C1 ports the fetch.

Android twin for 3.2: forgiving search is ported in the same pass (small). New in Town and the review gate are listed under C1.

Release gates (Anthony): device-check light/dark plus the 3.2 features on TestFlight, then an `approvals.md` line, then submit. Play production stays with Anthony.

## 4. Status (2026-12-14)
- **Built on `v3.2`:** commits 2a2aead + CI fix. `ios-test` workflow: **26 unit tests green** (SearchMatcher, ReviewGate, NewSpotsTracker, CatalogGuard + bundled-catalog integrity, consensus thresholds, New in Town copy and fire time, Siri search URL). The test target compiles the pure-logic files directly (no app host, so no CloudKit/Firebase start-up on the simulator).
- **Live catalog channel ON:** `docs/Restaurants.json` published on `main` (d3975ca); `https://compo-cf.github.io/woodlands-eats/Restaurants.json` serves 4,703 spots with an ETag.
- **Android (`main` 987bdfd):** forgiving search ported (`data/SearchMatcher.kt`) + first JVM tests in CI, green. Not released (no versionCode bump).

### Runbook: adding new spots (no app release)
1. Add or fix rows in `WoodlandsEats/Resources/Restaurants.json` on the release branch (one indented block per restaurant, new UUIDs, run `scripts/service_area.py` / `retag_areas.py` as usual).
2. Copy the same file to `docs/Restaurants.json` on **`main`** and push. iOS picks it up on next launch, or within 6 h on foreground (ETag check). 3.2+ devices see the spots under **New in Town** and get the 11:30 alert.
3. Never publish a file under 90% of the current count (CatalogGuard rejects it on 3.2+, but older versions have no guard). Removals of more than 10% must ship inside an app release.
4. Copy to Android `app/src/main/assets/restaurants.json` too (Android has no remote catalog until C1).

### Android still owes for 3.2 parity (C1)
- New in Town: remote catalog fetch (same URL, same guard), seen-ID diff in DataStore, Browse shelf, `WorkManager` or `AlarmManager` alert at 11:30, `stier://new` deep link.
- Review gate: Play In-App Review API behind the same rule (2nd+ launch, 2+ days, 5+ ranks, once per version, 120-day floor).
- Siri equivalent: static App Shortcuts (`shortcuts.xml`: Plan a Night Out, My Tiers, New in Town, Search).
- Tier picker TalkBack labels ("S tier, Elite") + haptic.

### Data notes found during the audit
- Some rows carry an `area` that disagrees with the street address (e.g. "3rd Coast BBQ", Spring TX 77386, tagged `atascocita`): nearest-centroid tagging. Worth a `retag_areas.py` pass against the address city before the next catalog push.
