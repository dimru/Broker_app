# Design Rules & System — key extracts (full doc in Drive)

Source: Drive `03 — Design Rules & System.md` (25,234 bytes). Working name **[BROKER]**; brand naming open (§14).

## Five rules
R1 **Trust is the interface** — evidence, attribution and a date, visible. No badge without a named verifier and a timestamp.
R2 **Show the real cost before the emotion** — 6% transfer tax, 3 months advance, loan/inspection fees at first interest. Most underrated differentiator; competitors drip-price, trust-poor markets punish it.
R3 **Assume a 2 GB Android on 3G, and a diaspora buyer on a MacBook** — two physics, per-surface budgets.
R4 **Amharic-first, not Amharic-translated** — Amharic is source; English derived. Ethiopian calendar, ETB conventions default.
R5 **Every dead end has a human** — phone, address, named person; never strand at "contact support."

## §2 Two-tier visual language (most important rule set)
**Verified badge anatomy:** what was verified · when · by whom + reference the user could quote. Rules: never render without `verified_at`; past expiry auto-downgrades to amber **"Verification expired — last checked 14 Aug 2026"**; tapping always opens the Evidence Sheet; **verifier's full name shown, never "our team."**
**Unverified:** grey outline, ⚪ never filled, never green, never checkmark; always says who listed it ("listed by seller"/"by agency"); never same colour family at any opacity/state; carries a Trust Score chip instead of a badge.
**Non-colour redundancy:** Tier A = filled, 6px radius, left rule 3px, ✓, "VERIFIED", #0E7C57. Tier B = outlined 1px, 6px radius, ⚪, "UNVERIFIED", #6B7280. **Grayscale print test is a design review gate.**
**Cards:** identical geometry; only trust language differs — difference in trust legible as difference in information, not design quality. Tier A badge row always above the fold; Tier A price line includes "± All-in: 48,800 upfront ▾".

## §3 Colour (token table — also in packages/tokens/tokens.json)
brand.primary #0B4F6C (8.6:1) · primaryDark #083A4F · accent.amber #E8A33D (text: ink only) · **verified.green #0E7C57 (5.4:1) — reserved, badge only, may not be used for success/buttons/charts/accents** · warning.amber.text #B54708 · danger.red #B42318 · unverified.grey #6B7280 · ink.900/600/400 · surface 0/50 · border.200.
Rules: amber never white text; never state by colour alone; **dark mode Phase 2, do not half-build.**

## §4 Core trust UX patterns
- **Evidence Sheet (signature):** bottom sheet triggered by any badge. Order: 1 what was checked (plain checklist) · 2 who (named verifier, role, initials) · 3 when (date + valid until) · 4 the document (PDF + reference no.) · 5 **what we did NOT check — the limitation list. "The most trust-building element in the entire product."**
- **Show-the-money block:** collapsed one line, expands full breakdown; for sales mandatory "Transfer tax (6%) ≈ ETB …" + "Title transfer with DARS/notary required"; vehicles plate/libre + insurance. **A fee discovered later that wasn't in this block is a P0 product bug.**
- **Honest enquiry (anti-Zillow):** "This goes to Yonas, who listed this flat. We don't sell your enquiry to other agents." If ever routed to a paying non-lister, UI must say so before submission and name the recipient — non-negotiable.
- **Speed-to-lead as user-facing promise:** agents see SLA timer; buyers see "Typically replies in 12 minutes · 94% within 1 hour" (published real median). Slipping agents ranked lower, visibly.
- **Verification status as first-class state machine:** Not requested → Queued (#4 in line, ~2 days) → In progress → Passed/Failed → Expired. Users see progress, not absence.
- Escrow tracker (Phase 2 spec): five-step horizontal tracker (Reservation→Verification→Contract→Handover→Release), amounts held, who acts next, timeout behaviour — dedicated calm screen.

## §5 Typography
Display 28/600/1.2 · H1 24 · H2 20 · **Price 20/600 tabular** · Body 16/400/1.55 · BodyS 14 · Label 12 +0.04em · Badge 12/600 +0.04em. Inter Latin, **Noto Sans Ethiopic** Amharic.
Rules: base body 16px never smaller on mobile (14 floor, secondary only) · **Ethiopic needs +1–2px size and +0.05–0.1 line-height vs Latin — set in token layer (`ethiopicOverrides`), never per-screen** · tabular numerals for all prices.

## §13 Token JSON (approved baseline → packages/tokens/tokens.json)
Colour, space [0,4,8,12,16,24,32,48], radius (chip 4/card 8/sheet 16/pill 999), type scale, ethiopicOverrides {sizeDelta 1, lineHeightDelta 0.08}, touch (minTarget 48, minGap 8), motion (150/250/400, cubic-bezier(0.2,0,0,1)), **budget (criticalCss 14KB, bundle 100KB, thumb 20KB, photo 120KB, apiPayload 50KB)**.

## §14 Open items
1. **Brand name + mark** — blocks store listing/domains/splash/badge lockup; decide this week.
2. **Figma library build order** — tokens → identity/trust components → listing cards → forms. Trust components before any screen.
3. Amharic copywriter from week 1.
4. Real-device bench (2+ Tecno/Infinix class + throttled 3G) from week 2.

## §15 Do/Don't (ten most violated)
Show name+date+ref on every badge · state what was NOT checked · all-in cost before emotion · say who receives the enquiry · expire badges automatically in UI · grey outline ⚪ for Unverified · Amharic first · skin at 3G on cheap Android · human exit on every empty/error · reserve green for verification only.
