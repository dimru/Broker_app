# Global Competitive Research — key extracts (full doc in Drive)

Source: Drive `01 — Global Competitive Research.md` (35,636 bytes). This is the extract that governs engineering.

## The thesis (exec summary)
No all-in-one broker app exists anywhere that works out of the box. Market splits into:
- **Horizontal classifieds** (Jiji, Dubizzle, OLX): infinite inventory, zero trust, zero transaction.
- **Vertical brokers** (Bayut, Cars24, LendingTree): deep trust, one category each.

**The gap: horizontal marketplace + vertical-grade trust + a real transaction layer.** One identity, one trust score, one wallet, four verticals.

Three features decide whether the product wins in Ethiopia:
1. Verified listing badge + agent licensing registry (Bayut TruCheck, localised)
2. Trust Score + escrow payment release (Cars24 safe payment, adapted to telebirr/CBE caps)
3. WhatsApp-first lead routing

## Ethiopian battlefield
- **Jiji** — 800-lb gorilla; free listings, premium placement monetisation; **zero trust layer**.
- **Qefira** — died 2023; the cautionary tale. Pure listing-ad revenue does not sustain a company. **You need a transaction layer.**
- Long tail (Engocha, Bet Delala, RealEthio, Gari, Foyat, Ashewa, ZeGululit, Zambil, eBuy, ChipChip) — fragmented, low verification.

## Regulatory physics → product requirements
- Land is state-owned; you sell the **leasehold** (99 yrs residential, 60–80 commercial) + structure. `lease_years_remaining` must be a first-class typed field.
- Title verification is manual & physical: Sub-City Land Administration Office visit, deed = **Mezgeb Werek / Karta**, check owner↔Kebele ID, liens, injunctions, lease standing, boundary survey, utility arrears. **Productise, cannot automate** — a workflow with a report, date and file reference.
- Transfer tax ~6% of registered value; contracts void without notary/court registration (Civil Code Art. 1723(1), via DARS). Surface in every calculator.
- **Real Estate Development and Immovable Property Marketing and Valuation Proclamation (Dec 2024)** — licensing/registration of agents, liaison brokers, valuators; bans false advertising. **Agent Registry = compliance moat + differentiator.**
- Foreign ownership opened (Oct 2025, Proc. 1388/2025): residential structures, USD 150k min, approved FX via Ethiopian banking, Ministry authorisation, DARS. **Diaspora vertical = real, high-value product line.**

## Payment rails
| Gateway | Fee | Notes |
|---|---|---|
| Chapa | 2.5% local / 1% intl | Best DX; hosted checkout, webhooks, sandbox; T+1–2 |
| SantimPay | not published | Strong in-person, 40k+ merchants |
| Payo | free | Bank-transfer fallback, HMAC webhooks |
| Direct telebirr | — | 3+ months onboarding; worth it at scale |

**Hard constraint:** telebirr ≈ ETB 75,000 and CBE Birr ≈ ETB 150,000 **per single payment**. Multi-part payments are a legal/technical necessity → deposit/instalments/**escrow tranches** as a core primitive; a payment plan that cannot be split into compliant tranches is rejected at creation.

## Connectivity reality
2–4 GB RAM devices, 2G/3G normal, metered data. **WhatsApp is the internet.** Offline-first (local SQLite source of truth, outbox, delta sync, sync-status indicators) is mandatory. Flutter app + SSR SEO web + WhatsApp Business API = three surfaces, one system.

## Decision D-001 (agreed, 5 Dec 2026)
Launch all four verticals **as surfaces**; two as **verified + transacted**:
- **Tier A — Verified + transacted:** rentals, vehicles. Full verification workflow, escrow, paid inspection/title revenue from day one.
- **Tier B — Listed only:** property sales, general goods. Live, searchable, indexed, labelled "Unverified — listed by seller". Near-zero ops cost; creates demand for Tier A upgrade.

Rationale: verification ops don't share across verticals; four verification businesses before revenue multiplies fixed cost and dilutes the trust brand; thin seeding in four categories lands below minimum viable density in all four. **Reversal cost if wrong:** low for Tier B, moderate for Tier A. Revisit at month 6 with liquidity data.

## Steal / reject
- **Steal:** TruCheck timestamped verification; licence validation as publish gate; dual verified/agent-fed + owner-direct inventory; agent reviews; mortgage calculator embedded; category structure; premium placement monetisation; Cars45 verticalisation playbook.
- **Reject:** trust vacuum (Jiji); subscription-first monetisation before traffic; agency credit-only economics.
