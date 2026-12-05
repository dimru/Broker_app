# Product Spec — key extracts (full doc in Drive)

Source: Drive `02 — Product Spec.md` (23,033 bytes). Extract that governs engineering.

## Positioning
One place to rent, buy, finance and sell in Ethiopia — and the only place where "Verified" means something.
- Jiji = breadth, no trust. Qefira = breadth, no transaction (dead). Us = breadth of surface, depth of trust, real transaction.
- **Brand promise (never break):** if we badge it Verified, we checked it, and we'll tell you exactly who checked it, when, and how.

## D-001 operationalised (Tier A vs B)
| | Tier A — Verified & Transacted | Tier B — Listed |
|---|---|---|
| Categories | Rentals · Vehicles | Property sales · General goods (Services later) |
| Badge | ✅ Verified (green, timestamped, named verifier) | ⚪ Unverified — listed by seller (grey) |
| Who posts | Verified agents/dealers + verified individuals | Anyone with a verified phone |
| Verification | Physical/doc before publish | ID + phone only; post-publish spot checks |
| Escrow | Yes | Yes above threshold (Phase 3) |
| Transaction support | Escrow, inspection, contract, ownership transfer | Messaging + safety guidance |

**Upgrade ladder is the business model.** Tier B page carries one quiet persistent CTA: "Sellers with Verified listings get 3–5× more enquiries. Get verified →" — backed by a **real computed number, never made up**.
Guardrails: Tier B never in Verified filters, never homepage hero, never a badge confusable with Verified. Verified = green seal + name + date; Unverified = grey outline + plain text; **no colour or icon shared**. Trust Score chip travels on Tier B instead.

## Personas
P1 Selam 28 renter (mobile, Amharic) · P2 Dawit 34 first car (mobile/WhatsApp) · P3 Hanna 41 diaspora (web, evening US) · P4 Yonas 39 agent (web back office) · P5 Meseret 45 car dealer (web + WhatsApp) · P6 Biruk 31 loan officer (lender portal) · P7 Tigist 26 casual seller (app only) · P8 Abebe 50 B2B procurement (web).
**The app is not the website shrunk; they serve different people.**

## IA
Consumer (5 bottom-nav max): Home · Search · [Sell] · Messages · Profile.
Agent back office: Dashboard · Leads · Listings · Pipeline · Verification · Wallet · Analytics · Team.
**Ops console (first-class, not an afterthought):** Verification queue · Moderation · Disputes · Escrow ledger · Lender panel · Agent registry. "Our competitive advantage is operated, not engineered."

## Journeys (acceptance targets)
- **J1 Selam rents a verified flat:** offline shell → 3 taps to filtered Tier A results → green seal "Verified 3 Dec 2026 by Hanna T. · ref AA/BO/…" → all-in money (rent 12,000 · advance 36,000 · deposit 12,000 · utilities est. 800) → structured "Book viewing" (date, time, party size) → agent lead inbox with speed-to-lead timer + WhatsApp thread → confirm → push + WhatsApp + calendar invite → request flat → contract draft → deposit via escrow → keys → release → 14-day review of agent + condition accuracy.
  **Success metric: view→booked-viewing and viewing→contract. These two numbers are the whole company in year one.**
- **J2 Dawit clean car:** inspection report (engine, transmission, suspension, electrical, chassis, brakes, tyres, OBD) + price rating + lien check (no bank lien, ownership chain, import docs) → optional second independent inspection → negotiate → **escrow in tranches respecting 75k/150k caps** → seller sees funded not released → handover at branch → buyer confirms → release → plate/libre checklist.
- **J3 Hanna diaspora:** verified title request → sub-city land office search → report + badge with file reference → live video walkthrough (recorded, attached) → POA templated to named powers, notarised, vaulted → FX-compliant payment via banking system, documented for repatriation → deal checklist (Ministry authorisation · DARS registration · notary · 6% transfer tax · title transfer) → **everything downloadable as a document pack** (the referral feature).
- **J4 Yonas leads:** inbox sorted by SLA risk (red breaching / amber approaching / grey cold); one-tap call/WhatsApp/mark contacted, every action logged; kanban New→Contacted→Viewing booked→Offer→Contract→Closed/Lost; dashboard incl. rank vs other agents in sub-city; wallet with verified credits; boost = 3 credits.
- **J5 Tigist fridge:** photo → AI suggests category/title/price → publish **< 90 s** → grey Unverified label, unembarrassing → quiet upgrade banner → buyer via WhatsApp + safe-exchange guidance.

## Data model (doc 02 §6, indicative — 04 is authoritative for DDL)
`users` (role[], trust_score) · `organisations` (type, tin, licence_no, licence_expiry, verified_at) · `memberships` · `agents` (licence_no, licence_verified_at, sub_city, rating, response_time) · `listings` (+ trust_tier, verified_at, verifier_id, verification_ref) · `listing_media` · per-vertical typed attrs: **rental_attrs** (lease_years_remaining, advance_months, deposit, furnished, bedrooms, sqm, utilities_est), **sale_attrs** (lease_years_remaining, title_status, permit_status, building_permit_no), **vehicle_attrs** (make, model, year, mileage, transmission, fuel, plate_no, lien_status, import_doc_status), **goods_attrs** · `verifications` (subject_type/subject_id, type, status, verifier_id, report_url, reference_no, performed_at, expires_at, cost) · `inspection_reports` · `enquiries` (**form_data, first_response_at, sla_seconds**) · `threads/messages` · `viewings` · `offers` · `deals` (checklist_state) · `contracts` (dars_ref, notary_ref) · `escrow_accounts/tranches` · `payments` (method, gateway, gateway_ref, fee) · `payouts` · `loan_requests/offers/applications` · `trust_scores` (components jsonb) · `reviews` (verified_transaction) · `saved_searches` · `notifications` · `documents` · `moderation_cases`.

## §10 Launch KPIs (north star = verified transactions/month)
Supply ≥ 40 verified per sub-city per vertical · search→enquiry ≥ 8% · ≥70% Tier A verified · ≥85% enquiries answered within SLA · verified-transaction review avg ≥ 4.3 · **0 tolerated fraud** · viewing→contract ≥ 15% · agent WAU ≥ 60% · verification revenue per ops FTE positive by month 6 · Tier B→A upgrade ≥ 10% by month 4.
**Kill criteria:** month 6 verified rentals in 3 sub-cities < 40, or search→enquiry < 4% → thesis is wrong, re-plan.

## §11 Phase 1 scope
Auth (phone OTP, ID, roles, am/en + om/ti strings prepared) · listings 4 verticals typed attrs + media + tier enforcement · search (universal, per-vertical filters, map, saved + alerts via push/SMS/WhatsApp) · **verification request→queue→report→badge→expiry** · **ops console** (queue, moderation, disputes, audit) · enquiries + agent inbox + **SLA timer** + WhatsApp threading · agent registry (licence, profile, reviews) · vehicle inspection booking + report viewer · favourites/recent/notifications · PWA + Flutter shell offline + data-saver · **Chapa for verification fees + boosts only (no escrow)** · admin analytics.
Out: escrow, lending, contracts/e-sign, subscriptions, diaspora/POA, video tours, AI valuation, owned inventory, power tools, leaderboards.

## §12 Open questions carried into Gate planning
1. Wallet caps — verify current telebirr/CBE limits with Chapa during onboarding.
2. Escrow licensing — bank partner? decides Phase 2 vs 3.
3. Verification capacity — lawyer + mechanic in-house or hire? **sets launch date more than any engineering estimate.**
4. Launch sub-cities — proposed **Bole, Yeka, Nifas Silk-Lafto**. (Confirm; our seed uses Bole/Yeka/Kirkos only as fixture geography.)
5. **Name and brand** — still open.
