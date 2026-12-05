# Spec alignment — schema vs `04-technical-architecture.md` §5

Per §11 **the document wins** over the build brief wherever they disagree. Where
Phase 0 originally followed the brief, the schema has been realigned to doc 04.

| Area | Brief (original Phase 0 build) | Doc 04 §5 (adopted) | Action |
|---|---|---|---|
| vertical enum | `rental, vehicle, property_sale, general_goods` | `rental, sale, vehicle, goods` | **renamed to doc 04** |
| verification model | per-listing rows with `listing_id` | polymorphic `subject_type` + `subject_id` | **adopted doc 04** |
| badge storage | pointer `verification_ref` → `verifications.id` | denormalised `verified_at, verifier_id, verification_ref, verification_expires_at` on `listings` | **adopted doc 04**, pointer removed |
| audit function name | `write_audit` | `log_audit` | **kept `write_audit`** (brief §2.3 is explicit; flagged for sign-off) |
| sub-cities | `sub_cities` reference table | `sub_city text` on `listings` | **adopted doc 04**, table dropped |
| listing status enum | `draft, pending_verification, active, suspended, closed` | `draft, pending_verification, active, paused, sold, expired, removed` | **adopted doc 04**; lapse ⇒ `expired` |
| lease_years_remaining | required integer for property | not in doc 04 §5 (it lives in `rental_attrs`/`sale_attrs` in doc 02 §6) | **kept** as typed column per brief §2.2 + doc 02; documented deviation |
| staff model | `staff_members` table + `ops_verifiers` | `users.role[]` | **adopted doc 04** (`users.roles` + `is_staff()`), tables dropped |

## Deviations we made against doc 04, and why (reported, not silent)

1. **`now()` inside the CHECK (doc §5.1).** The doc's `tier_a_requires_verification`
   embeds `verification_expires_at > now()`. That makes a `pg_dump`/restore of an
   expired-but-active row fail validation. We keep every structural part of the
   check and enforce liveness in `trg_live_verification` (same insert/update paths).
   Net guarantee is identical: **no active Tier A row without a live, named,
   dated, referenced verification**, tested at 01 #7–8 and 02 #13.
2. **`expires_at > performed_at` guard (I-L6)** added as `badge_fields_verify_first` —
   doc has the equivalent only inside the escrow/verification text.
3. **Badge-field protection trigger** (`trg_protect_badge_fields`): doc 04 writes
   badge fields through functions; we additionally make a direct client UPDATE of
   those four columns impossible (42501), so forgery is blocked at the schema, not
   just by convention. Tested at 03 #10.
4. **`one_passed_verification_per_subject` index predicate** cannot use `now()`
   (not IMMUTABLE). Liveness half enforced in `issue_verification()`; tested 02 #12.

## Not yet modelled (doc 02 §6, arrive with their gates)
`organisations`, `memberships`, `agents`, `listing_media`, per-vertical attribute
tables, `enquiries`, `threads/messages`, `viewings`, `offers`, `deals`, `contracts`,
`escrow_*`, `payments`, `payouts`, `loan_*`, `trust_scores`, `reviews`,
`saved_searches`, `notifications`, `documents`, `moderation_cases`.
