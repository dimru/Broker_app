// Types for sell-core.mjs. The executable module is plain JS so node:test can run
// the exact file the app imports, with no transpile step — the same arrangement as
// badge-core.mjs. This file is the app-facing contract.

export type Vertical = "rental" | "sale" | "vehicle" | "goods";
export type Tier = "A" | "B";
export type ListingStatus = "draft" | "pending_verification" | "active";

export interface DraftInput {
  vertical: Vertical | "";
  title: string;
  description: string;
  /** As typed, in birr. A string because an empty field and 0 are different things. */
  price: string;
  subCity: string;
  /** Required for rental and sale (`property_requires_lease_years`). */
  leaseYearsRemaining: string;
  bedrooms: string;
  furnished: string;
}

export interface FieldError {
  field: keyof DraftInput;
  message: string;
}

export interface DraftListing {
  vertical: Vertical;
  tier: Tier;
  title: string;
  description: string | null;
  price_etb: number;
  sub_city: string;
  lease_years_remaining: number | null;
  attributes: Record<string, unknown>;
}

export type ValidationResult =
  | { ok: true; listing: DraftListing }
  | { ok: false; errors: FieldError[] };

export declare const EMPTY_DRAFT: DraftInput;
export declare const LAUNCH_SUB_CITIES: readonly string[];

export declare function tierForVertical(vertical: Vertical): Tier;
export declare function validateDraft(input: DraftInput): ValidationResult;
export declare function nextStep(
  tier: Tier,
  status: ListingStatus,
): { key: "done" | "request_verification" | "waiting" | "publish"; label: string };
export declare function formatBirr(n: number): string;
