// CostBreakdown logic — doc 03 §4.2 "Show the real cost before the emotion".
// R2 is our most underrated differentiator; a fee discovered later that was not in
// this block is a P0 product bug (doc 03 §15).

export const TRANSFER_TAX_RATE = 0.06; // doc 01 §2.2 — ~6% of registered value

/**
 * Rent: rent + advance + deposit + agent commission + utilities estimate.
 * @param {{ rentMonthly:number, advanceMonths:number, deposit:number, agentCommission?:number, utilitiesMonthly?:number }} i
 */
export function rentalCostBreakdown(i) {
  requirePositive(i.rentMonthly, "rentMonthly");
  const advance = i.rentMonthly * (i.advanceMonths ?? 0);
  const deposit = i.deposit ?? 0;
  const commission = i.agentCommission ?? 0;
  const utilities = i.utilitiesMonthly ?? 0;
  const upfront = i.rentMonthly + advance + deposit + commission;
  return {
    lines: [
      { label: "Rent", amount: i.rentMonthly },
      { label: `Advance (${i.advanceMonths} months)`, amount: advance },
      { label: "Deposit", amount: deposit },
      { label: "Agent commission", amount: commission },
      { label: "Utilities (est.)", amount: utilities, note: "per month" },
    ],
    upfront,                       // the number that matters (doc 03 §4.2)
    monthlyThereafter: i.rentMonthly + utilities,
    currency: "ETB",
  };
}

/**
 * Sale: price + 6% transfer tax, plus the DARS note that must never be omitted.
 * @param {{ priceEtb:number, agentCommission?:number }} i
 */
export function saleCostBreakdown(i) {
  requirePositive(i.priceEtb, "priceEtb");
  const tax = roundEtb(i.priceEtb * TRANSFER_TAX_RATE);
  const commission = i.agentCommission ?? 0;
  return {
    lines: [
      { label: "Price", amount: i.priceEtb },
      { label: "Transfer tax (6%)", amount: tax, note: "≈ of registered value" },
      { label: "Agent commission", amount: commission },
    ],
    upfront: i.priceEtb + tax + commission,
    monthlyThereafter: null,
    currency: "ETB",
    legalNote: "Title transfer with DARS/notary required (Civil Code Art. 1723(1)).",
  };
}

/**
 * Vehicle: price + plate/libre transfer + insurance estimate.
 */
export function vehicleCostBreakdown(i) {
  requirePositive(i.priceEtb, "priceEtb");
  const transferFee = i.transferFee ?? 0;
  const insurance = i.insuranceEstimate ?? 0;
  return {
    lines: [
      { label: "Price", amount: i.priceEtb },
      { label: "Plate/libre transfer", amount: transferFee },
      { label: "Insurance (est.)", amount: insurance },
    ],
    upfront: i.priceEtb + transferFee + insurance,
    monthlyThereafter: null,
    currency: "ETB",
  };
}

export function formatEtb(n) {
  return `ETB ${new Intl.NumberFormat("en-US").format(Math.round(n))}`;
}

function roundEtb(n) { return Math.round(n); }
function requirePositive(n, name) {
  if (typeof n !== "number" || Number.isNaN(n) || n <= 0) {
    throw new Error(`${name} must be a positive number (got ${n})`);
  }
}
