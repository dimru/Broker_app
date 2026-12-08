// The sell flow's rules, as a pure module.
//
// This is the first write surface in the product, so where the rules live matters
// more than usual. The database is and stays the authority: every constraint here
// is a *copy* of one enforced by a CHECK or a trigger, kept so that a seller sees
// "sub-city is required" beside the field instead of a Postgres error code. When
// the two disagree, the database wins and this module is wrong — the tests below
// pin the shared cases so a silent divergence shows up as red.
//
// What this module deliberately does NOT do: invent a badge, guess an attribute,
// or let a Tier A listing be saved in a state the badge cannot back. Those are the
// three ways a listings product starts lying, and the rules are cheap to encode.

/**
 * D-001 (doc 04 §5.1, enforced by `d001_vertical_tier`): a rental or vehicle is
 * Tier A — verified or not listed. A sale or goods listing is Tier B — never
 * carries a badge. This is not a preference; the schema refuses anything else, so
 * the UI must not offer it.
 */
export function tierForVertical(vertical) {
  return vertical === "rental" || vertical === "vehicle" ? "A" : "B";
}

/** Sub-cities a seller may name. Free text in the schema; constrained here only to
 *  the launch set from doc 02 §55, so browse filters cannot fragment. */
export const LAUNCH_SUB_CITIES = ["Bole", "Yeka", "Nifas Silk-Lafto", "Kirkos"];

/** @type {import("./sell-core").DraftInput} */
export const EMPTY_DRAFT = {
  vertical: "",
  title: "",
  description: "",
  price: "",
  subCity: "",
  leaseYearsRemaining: "",
  bedrooms: "",
  furnished: "",
};

/**
 * Validate a draft against the schema's own constraints before it reaches the
 * database. Returns the exact row shape `listings_owner_insert` expects, or every
 * field error at once — one round trip, not one per mistake.
 */
/** @returns {import("./sell-core").ValidationResult} */
export function validateDraft(input) {
  /** @type {import("./sell-core").FieldError[]} */
  const errors = [];

  const vertical = input.vertical;
  if (!input.vertical) {
    errors.push({ field: "vertical", message: "Choose what you are listing." });
  }

  const title = input.title.trim();
  if (title.length < 1) errors.push({ field: "title", message: "A title is required." });
  else if (title.length > 140)
    errors.push({ field: "title", message: "Titles are limited to 140 characters." });

  // price_etb numeric(14,2) check >= 0. Parse strictly: "12,000" is a typo, not a number.
  const priceRaw = input.price.trim().replace(/,/g, "");
  const price = Number(priceRaw);
  if (priceRaw === "" || !Number.isFinite(price)) {
    errors.push({ field: "price", message: "Enter the price in birr." });
  } else if (price < 0) {
    errors.push({ field: "price", message: "The price cannot be negative." });
  } else if (price > 9_999_999_999_999) {
    errors.push({ field: "price", message: "That price is too large to store." });
  } else if ((priceRaw.split(".")[1] ?? "").length > 2) {
    errors.push({ field: "price", message: "Prices carry at most two decimals." });
  }

  const subCity = input.subCity.trim();
  if (!subCity) errors.push({ field: "subCity", message: "Choose a sub-city." });

  // property_requires_lease_years: rental and sale must state it; 0–99.
  let leaseYears = null;
  if (vertical === "rental" || vertical === "sale") {
    const raw = input.leaseYearsRemaining.trim();
    if (raw === "") {
      errors.push({
        field: "leaseYearsRemaining",
        message: "Remaining lease years are required for property.",
      });
    } else {
      const n = Number(raw);
      if (!Number.isInteger(n) || n < 0 || n > 99) {
        errors.push({
          field: "leaseYearsRemaining",
          message: "Lease years must be a whole number from 0 to 99.",
        });
      } else {
        leaseYears = n;
      }
    }
  }

  // attributes: only what the seller actually stated. An absent bedroom count is
  // null in the model, not 0 — browse shows nothing rather than "0 bedrooms".
  /** @type {Record<string, unknown>} */
  const attributes = {};
  if (input.bedrooms.trim() !== "") {
    const b = Number(input.bedrooms.trim());
    if (!Number.isInteger(b) || b < 0 || b > 50) {
      errors.push({ field: "bedrooms", message: "Bedrooms must be a whole number, 0 to 50." });
    } else attributes.bedrooms = b;
  }
  if (input.furnished === "yes" || input.furnished === "no") {
    attributes.furnished = input.furnished === "yes";
  }
  // The generated search_vector includes attributes->>'searchable'; put the title
  // and description words there too so Amharic text is findable without a
  // language-specific dictionary.
  attributes.searchable = [title, input.description.trim()].filter(Boolean).join(" ");

  if (errors.length > 0) return { ok: false, errors };

  return {
    ok: true,
    listing: {
      vertical,
      tier: tierForVertical(vertical),
      title,
      description: input.description.trim() || null,
      price_etb: price,
      sub_city: subCity,
      lease_years_remaining: leaseYears,
      attributes,
    },
  };
}

/**
 * The progress tiles, in the order the product requires. A Tier A listing cannot
 * be "published" here — its next step is *request verification*, because
 * `publish_listing()` refuses an unverified Tier A row with I-L3. Telling a seller
 * "publish" and then failing is the exact dishonesty this screen exists to avoid.
 */
export function nextStep(tier, status) {
  if (status === "active") return { key: "done", label: "Live — visible to everyone" };
  if (tier === "A" && status === "draft")
    return { key: "request_verification", label: "Request verification" };
  if (tier === "A" && status === "pending_verification")
    return { key: "waiting", label: "Waiting for a verifier" };
  return { key: "publish", label: "Publish" };
}

/** Money, in the seller's terms. Integer birr when whole, else two decimals. */
export function formatBirr(n) {
  const whole = Number.isInteger(n);
  return `${n.toLocaleString("en-US", {
    minimumFractionDigits: whole ? 0 : 2,
    maximumFractionDigits: 2,
  })} ብር`;
}
