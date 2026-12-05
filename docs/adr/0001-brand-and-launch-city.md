# ADR 0001 · Brand and launch city

**Status:** accepted (owner decision, 2026-12-05)
**Supersedes:** brief §0 `LAUNCH_SUB_CITY: "Bole, Addis Ababa"` and doc 02 §12 open question 4.

## Decision
- **Brand:** `WolloNet` — replaces every `{BRAND}` token in user-facing context.
  Repo folder stays `{BRAND}-os` locally; the remote keeps its name `Broker_app`.
- **Launch market:** **Dessie City** (South Wollo Zone, Amhara Region) — not Addis Ababa.

## Consequences that must be built, not assumed
1. **Land-office target changes.** Doc 01's verification workflow names Addis *sub-city*
   land administration offices (Bole, Kirkos, Yeka…). For Dessie the search is run at the
   **Dessie City Administration land office** (Amhara region); the deed/Karta practice is
   the same physical, un-digitised process. The Evidence Sheet must name the office
   actually visited — never a template Addis office.
2. **`listings.sub_city` semantics.** Doc 04 §5.1 fixes the column name `sub_city text`.
   We keep the name (doc wins) but define it as *administrative locality*: at launch it
   stores `'Dessie'`. If woreda/kebele filtering is needed later it can be added without
   renaming this column. Recorded in `docs/db/spec-alignment.md`.
3. **Liquidity assumptions change.** Doc 02/04 target Addis density (≥40 verified listings
   per sub-city per vertical). Dessie is a smaller market; Phase-1 launch criteria must be
   re-based on Dessie supply before Gate 3. Flagged, not fudged.
4. **Payments.** Chapa/telebirr/CBE rails are national — no change; wallet caps unchanged.
5. **Store metadata, domain, badge lockup** now use WolloNet. `.et` registration via Ethio
   Telecom is required for local credibility (doc 05 §3).

## Name-collision notes
- No Ethiopian company trading as "WolloNet" surfaced in search.
- **WoredaNET** (government network programme) is one letter-sound away; expect search
  confusion. Mitigation: always pair the wordmark with the seal glyph; own
  `wollonet.com` + `wollonet.et` and common misspellings if budget allows.
- Domain availability is **not asserted** by this ADR. DNS signal on 2026-12-05:
  `wollonet.com` resolves (likely taken), `wollonet.et` no response (possibly free).
  Verify at Cloudflare Registrar (.com) and Ethio Telecom (.et) before any claim.
