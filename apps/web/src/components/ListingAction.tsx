"use client";

// The action a seller takes on their own listing, wired to the server action.
//
// The label comes from nextStep() in sell-core, so the button and the sentence
// beside it can never disagree — and, more importantly, a Tier A draft can never
// be offered "publish", because publish_listing() would refuse it with I-L3.

import { useState, useTransition } from "react";
import { askForVerification, publishListing, type SaveResult } from "@/lib/sell-actions";
import { nextStep, type ListingStatus } from "@/lib/sell-core";

export function ListingAction({
  listingId,
  tier,
  status,
}: {
  listingId: string;
  tier: "A" | "B";
  status: ListingStatus;
}) {
  const [pending, start] = useTransition();
  const [outcome, setOutcome] = useState<SaveResult | null>(null);

  const step = nextStep(tier, status);

  // Nothing to do on a live listing; its state is the answer.
  if (step.key === "done") return null;

  // A Tier A listing waiting on a verifier has no button: there is nothing the
  // seller can do, and a disabled button would imply otherwise.
  if (step.key === "waiting") {
    return <p className="small muted">ባለሙያ እስኪመረምር ይጠበቃል።</p>;
  }

  const run = () => {
    start(async () => {
      setOutcome(
        step.key === "request_verification"
          ? await askForVerification(listingId)
          : await publishListing(listingId),
      );
    });
  };

  return (
    <>
      <button type="button" className="btn-primary btn-small" onClick={run} disabled={pending}>
        {pending ? "…" : step.label}
      </button>
      {outcome && outcome.ok === false && (
        <p className="field-error" role="alert">
          {outcome.message}
        </p>
      )}
    </>
  );
}
