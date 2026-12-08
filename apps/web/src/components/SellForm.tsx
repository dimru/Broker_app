"use client";

// The sell form. Client-side only because a form needs state; everything it decides
// lives in sell-core.mjs, which is tested without a browser.
//
// Two screens in one component: write the listing, then see what happens next. The
// second screen exists because a Tier A listing CANNOT be published from here —
// publish_listing() refuses it until a verifier has issued live evidence (I-L3).
// Showing a "publish" button that fails would be the product lying to a seller, so
// the button it shows instead is "request verification".

import { useState, useTransition } from "react";
import { saveDraft, type SaveResult } from "@/lib/sell-actions";
import {
  EMPTY_DRAFT,
  LAUNCH_SUB_CITIES,
  formatBirr,
  nextStep,
  tierForVertical,
  validateDraft,
  type DraftInput,
  type DraftListing,
  type FieldError,
  type Vertical,
} from "@/lib/sell-core";

const VERTICALS: { value: Vertical; am: string; en: string }[] = [
  { value: "rental", am: "ኪራይ", en: "Rental" },
  { value: "sale", am: "ሽያጭ", en: "For sale" },
  { value: "vehicle", am: "ተሽከርካሪ", en: "Vehicle" },
  { value: "goods", am: "ዕቃ", en: "Goods" },
];

type Phase =
  | { kind: "write" }
  | { kind: "check"; listing: DraftListing }
  | { kind: "saved"; listingId: string; tier: "A" | "B" };

export function SellForm({ signedIn }: { signedIn: boolean }) {
  const [draft, setDraft] = useState<DraftInput>(EMPTY_DRAFT);
  const [errors, setErrors] = useState<FieldError[]>([]);
  const [phase, setPhase] = useState<Phase>({ kind: "write" });
  const [saving, startSaving] = useTransition();
  const [outcome, setOutcome] = useState<SaveResult | null>(null);

  const set = (field: keyof DraftInput) => (e: { target: { value: string } }) => {
    setDraft((d) => ({ ...d, [field]: e.target.value }));
    // Clear the error for the field being edited, and only that one — leaving the
    // rest visible is what lets a seller fix several things in one pass.
    setErrors((es) => es.filter((x) => x.field !== field));
  };

  const errorFor = (field: keyof DraftInput) => errors.find((e) => e.field === field)?.message;

  const isProperty = draft.vertical === "rental" || draft.vertical === "sale";

  function check(e: { preventDefault: () => void }) {
    e.preventDefault();
    const result = validateDraft(draft);
    if (!result.ok) {
      setErrors(result.errors);
      return;
    }
    setErrors([]);
    setPhase({ kind: "check", listing: result.listing });
  }

  if (phase.kind === "check") {
    const listing = phase.listing;
    const step = nextStep(listing.tier, "draft");
    return (
      <section className="section" aria-labelledby="check-heading">
        <div className="section-head section-head--stack">
          <span className="section-kicker latin" lang="en">
            Step 2 of 2
          </span>
          <h2 id="check-heading">ይህን ይመልከቱ</h2>
        </div>

        <article className="card" style={{ maxWidth: 560 }}>
          <div className="card-body">
            <p className="card-meta">
              {VERTICALS.find((v) => v.value === listing.vertical)?.am}
              {" · "}
              {listing.sub_city}
              {" · "}
              <span className="latin" lang="en">
                Tier {listing.tier}
              </span>
            </p>
            <h3 className="card-title">{listing.title}</h3>
            <p className="detail-price latin" lang="en">
              {formatBirr(listing.price_etb)}
            </p>
            {listing.description && <p className="muted">{listing.description}</p>}
            {listing.lease_years_remaining !== null && (
              <p className="small muted">
                ቀሪ የሊዝ ዓመት: {listing.lease_years_remaining}
              </p>
            )}
          </div>
        </article>

        {/* The honesty block: what happens next, stated before the button. */}
        <div className="notice" role="status">
          {listing.tier === "A" ? (
            <>
              <p>
                <strong>ይህ ማስታወቂያ አረንጓዴ ማህተም ይፈልጋል።</strong>
              </p>
              <p className="muted small">
                ኪራይና ተሽከርካሪ ከመታየቱ በፊት በባለሙያ መረጋገጥ አለበት። ቀጣዩ እርምጃ{" "}
                <strong>{step.label}</strong> ነው — ማስታወቂያው ወዲያውኑ አይታይም።
              </p>
              <p className="muted small latin" lang="en">
                Rentals and vehicles are Tier A: this goes to a verifier before anyone
                can see it. It will not appear in browse today.
              </p>
            </>
          ) : (
            <>
              <p>
                <strong>ይህ ማስታወቂያ አረንጓዴ ማህተም አይይዝም።</strong>
              </p>
              <p className="muted small">
                ሽያጭና ዕቃ በ Tier B ነው — ያለ ማህተም ይታያል፣ «ያልተረጋገጠ» በሚል ስም ብቻ።
              </p>
              <p className="muted small latin" lang="en">
                Sale and goods listings are Tier B: visible without a seal, always
                labelled unverified. That label is not a defect — it is the product.
              </p>
            </>
          )}
        </div>

        {outcome && outcome.ok === false && (
          <p className="field-error" role="alert">
            {outcome.message}
          </p>
        )}

        <div className="row-actions">
          <button type="button" className="btn-ghost" onClick={() => setPhase({ kind: "write" })}>
            አርትዕ
          </button>
          {/* No publish button. A Tier A listing cannot be published from here —
              publish_listing() refuses it without live evidence (I-L3) — and a Tier B
              listing should not go live before the seller has seen it saved at least
              once. Saving the draft is the honest action at this point. */}
          <button
            type="button"
            className="btn-primary"
            disabled={!signedIn || saving}
            onClick={() =>
              startSaving(async () => {
                setOutcome(await saveDraft(draft));
              })
            }
          >
            {saving ? "በማስቀመጥ ላይ…" : "ረቂቅ አስቀምጥ"}
          </button>
        </div>
        {!signedIn && (
          <p className="small muted">
            ለማስቀመጥ መግባት ያስፈልጋል። መግቢያው (OTP) አሁንም አልተጨመረም፤ ማስታወቂያው ሳይቀመጥ
            ይቀራል — እና ያ እውነት ነው።
          </p>
        )}
        {signedIn && (
          <p className="small muted">
            ረቂቁ ብቻ ይቀመጣል። ማስታወቂያው ለህዝብ አይታይም — ለማሳየት ተጨማሪ እርምጃ ያስፈልጋል።
          </p>
        )}
      </section>
    );
  }

  return (
    <form className="section" onSubmit={check} noValidate>
      <div className="section-head section-head--stack">
        <span className="section-kicker latin" lang="en">
          Step 1 of 2
        </span>
        <h2>ምን ይሸጣሉ?</h2>
        <p className="muted small">
          ፎቶዎች አሁን አይደለም። የዚህ ምርት ማህተም ነው፣ ፎቶ አይደለም።
          {" "}<span className="field-opt">አማራጭ</span> የሚለው ካልተጻፈ መስኩ ያስፈልጋል።
        </p>
      </div>

      <div className="form-grid">
        <label className="field field--wide" htmlFor="vertical">
          ዓይነት
          <select id="vertical" value={draft.vertical} onChange={set("vertical")} aria-invalid={Boolean(errorFor("vertical"))}>
            <option value="">— ይምረጡ —</option>
            {VERTICALS.map((v) => (
              <option key={v.value} value={v.value}>
                {v.am} <span lang="en">({v.en})</span>
              </option>
            ))}
          </select>
          {errorFor("vertical") && <span className="field-error">{errorFor("vertical")}</span>}
        </label>

        {draft.vertical && (
          <p className="form-hint" role="status">
            {tierForVertical(draft.vertical as Vertical) === "A"
              ? "Tier A — በባለሙያ መረጋገጥ ይፈልጋል፤ ማህተም ከተሰጠ በኋላ ብቻ ይታያል።"
              : "Tier B — ማህተም አይኖረውም፤ «ያልተረጋገጠ» በሚል ስም ይታያል።"}
          </p>
        )}

        <label className="field field--wide" htmlFor="title">
          ርዕስ
          <input
            id="title"
            value={draft.title}
            onChange={set("title")}
            maxLength={140}
            aria-invalid={Boolean(errorFor("title"))}
            aria-describedby="title-help"
          />
          <span id="title-help" className="small muted">
            {draft.title.length}/140
          </span>
          {errorFor("title") && <span className="field-error">{errorFor("title")}</span>}
        </label>

        <label className="field field--wide" htmlFor="price">
          ዋጋ (ብር)
          <input
            id="price"
            inputMode="decimal"
            value={draft.price}
            onChange={set("price")}
            aria-invalid={Boolean(errorFor("price"))}
          />
          {errorFor("price") && <span className="field-error">{errorFor("price")}</span>}
        </label>

        <label className="field field--wide" htmlFor="subCity">
          ክፍለ ከተማ
          <select id="subCity" value={draft.subCity} onChange={set("subCity")} aria-invalid={Boolean(errorFor("subCity"))}>
            <option value="">— ይምረጡ —</option>
            {LAUNCH_SUB_CITIES.map((s) => (
              <option key={s} value={s}>
                {s}
              </option>
            ))}
          </select>
          {errorFor("subCity") && <span className="field-error">{errorFor("subCity")}</span>}
        </label>

        {isProperty && (
          <label className="field field--wide" htmlFor="lease">
            ቀሪ የሊዝ ዓመት
            <input
              id="lease"
              inputMode="numeric"
              value={draft.leaseYearsRemaining}
              onChange={set("leaseYearsRemaining")}
              aria-invalid={Boolean(errorFor("leaseYearsRemaining"))}
            />
            {errorFor("leaseYearsRemaining") && (
              <span className="field-error">{errorFor("leaseYearsRemaining")}</span>
            )}
          </label>
        )}

        {isProperty && (
          <label className="field field--wide" htmlFor="bedrooms">
            <span className="field-label">መኝታ ቤቶች <em className="field-opt">አማራጭ</em></span>
            <input
              id="bedrooms"
              inputMode="numeric"
              value={draft.bedrooms}
              onChange={set("bedrooms")}
              aria-invalid={Boolean(errorFor("bedrooms"))}
            />
            {errorFor("bedrooms") && <span className="field-error">{errorFor("bedrooms")}</span>}
          </label>
        )}

        {isProperty && (
          <label className="field field--wide" htmlFor="furnished">
            <span className="field-label">የቤት ዕቃ <em className="field-opt">አማራጭ</em></span>
            <select id="furnished" value={draft.furnished} onChange={set("furnished")}>
              <option value="">— አልተገለጸም —</option>
              <option value="yes">አለ</option>
              <option value="no">የለም</option>
            </select>
          </label>
        )}

        <label className="field field--full" htmlFor="description">
          <span className="field-label">መግለጫ <em className="field-opt">አማራጭ</em></span>
          <textarea id="description" value={draft.description} onChange={set("description")} rows={4} />
        </label>
      </div>

      {errors.length > 0 && (
        <p className="field-error" role="alert">
          {errors.length} ነጥቦችን ማስተካከል ያስፈልጋል።
        </p>
      )}

      <div className="row-actions">
        <button type="submit" className="btn-primary">
          ቀጣይ
        </button>
      </div>
    </form>
  );
}
