# Split Fair — App Store Listing Metadata

## App Store (iOS)

### Name (30 chars max)
Split Fair

### Subtitle (30 chars max)
Fair rent for every roommate

### Category
Primary: Productivity
Secondary: Utilities
_(corrected 2026-11-26 — this file previously said Finance/Utilities; the app has actually been live under Productivity/Utilities since 1.1.10. Category changes need Nico in ASC; this just syncs the doc to reality.)_

### Price
Free, with two one-time in-app purchases: $1.99 (PDF export + saved configs) and $2.99 (remove all ads, includes everything in the $1.99 tier)
_(corrected 2026-11-26 — this file previously described two separate $1.99 purchases. The app actually ships two tiers, $1.99 and $2.99 — see `lib/models/iap_service.dart`. Neither tier was mentioned by name in the live App Store description before this draft; the $2.99 tier wasn't mentioned at all.)_

---

### Description (4000 chars max)
_(base text below matches what's actually live today, pulled via the App Store lookup API 2026-11-26 — only change is the new paragraph adding the missing $2.99 tier, which the live listing never mentioned)_

Splitting rent equally? That's not fair — and you know it.

Split Fair calculates what each roommate should actually pay based on room size, features, and quality. The master suite with an en-suite bathroom shouldn't cost the same as the converted closet down the hall.

HOW IT WORKS
1. Enter your total monthly rent
2. Add each room with its square footage
3. Score room features — private bath, parking spot, balcony, natural light, and more
4. Get an instant, balanced breakdown of what everyone owes

FEATURES
• Smart room scoring — size, private bathroom, parking, walk-in closet, balcony, A/C, natural light
• Visual balance scale showing how fair the split is
• Donut chart breakdown by roommate
• Save multiple configurations (moving? new roommate? compare scenarios)
• Export a shareable PDF breakdown
• Works for 2–10 rooms
• No accounts, no sign-ups, no subscriptions

PERFECT FOR
• Roommates moving into a new place
• Adding or replacing a roommate mid-lease
• Settling the "why do we pay the same?" argument once and for all

Split Fair uses a point-based scoring system that weighs room size and amenities to produce a mathematically balanced rent split. No guesswork, no awkward negotiations — just math.

One-time purchase of $1.99 unlocks saving configurations and PDF export — or watch a short ad to export for free, no purchase required. Want the app completely ad-free? A one-time $2.99 purchase removes every ad, banners and videos both, and includes PDF export and saved configs too. The core calculator is always free either way.

Split Fair: because "let's just split it evenly" is only fair when the rooms are too.

---

### Keywords (100 chars max)
rent,split,roommate,calculator,fair,share,apartment,housing,expense,divide,PDF,utility
_(unchanged this run — flagged for a future pass, not re-verified against ASC live since there's no read API for this field)_

### Support URL
https://split-fair.github.io/

### Privacy Policy URL
https://split-fair.github.io/privacy-policy.html

---

## Google Play Listing

### App Name (50 chars max)
Split Fair — Rent Calculator

### Short Description (80 chars max)
Fair rent splitting for roommates — weighted by room size & features.

### Full Description (4000 chars max)

Stop splitting rent down the middle when rooms aren't created equal.

Split Fair calculates each roommate's fair share of rent based on what their room actually offers — not a flat 50/50 that benefits whoever got the better room.

HOW IT WORKS
Enter the total monthly rent, add each room, and rate it by size and features. Split Fair's scoring system turns every room into a number, then divides rent proportionally. Bigger room with a private bathroom? You pay more. Windowless cube next to the boiler? You pay less.

ROOM SCORING SYSTEM
★ Square footage — the foundation of every split
★ Private bathroom +40 pts
★ Parking spot +30 pts
★ Balcony or patio +20 pts
★ Walk-in closet +15 pts
★ In-room A/C unit +10 pts
★ Floor level bonus (up to +12 pts)
★ Natural light rating (1–10)
★ Quietness rating (1–10)
★ Storage space rating (1–10)

FEATURES
✓ 2 to 6 roommates supported
✓ Named rooms — everyone sees their own number
✓ Visual scale showing relative room value
✓ Save configurations — reload when roommates change
✓ Share results instantly via any app
✓ Address history for quick re-entry

PDF EXPORT ($1.99 one-time purchase)
Professional printable PDF with full room breakdown. One-time purchase, no subscription.

SAVED CONFIGS ($1.99 one-time purchase)
Save unlimited room setups and reload them whenever roommates change. One-time purchase.

No accounts. No login. No personal data collected.

Split Fair: because "just split it evenly" is only fair when the rooms are too.

### Category
Finance

### Content Rating
Everyone

### Tags
rent, roommate, calculator, split, apartment, utilities, finance, housing

---

## Screenshot Captions (App Store order)

1. "Stop splitting rent 50/50" — Room list view showing different rooms with sqft and features
2. "Every feature has a price" — Scoring explainer with points breakdown
3. "See exactly who pays what" — Results screen with names, amounts, and visual split
4. "Save your roommate setup" — Saved configurations sheet
5. "PDF that settles the argument" — PDF export unlock / results detail

---

## What's New (Version 1.1.0)

Per-room scoring improvements and PDF export. See why every cent of your rent split is fair.
