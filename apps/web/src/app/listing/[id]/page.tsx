import Link from "next/link";
import { notFound } from "next/navigation";
import { TibebBand } from "@/components/Tibeb";
import { VerificationBadge } from "@/components/VerificationBadge";
import { getListing, getEvidence } from "@/lib/listings";
import { formatEtb, VERTICAL_LABELS, type Vertical } from "@/lib/listing";

export const revalidate = 60;

function fmtDate(iso: string): string {
  return new Intl.DateTimeFormat("am-ET", { dateStyle: "long" }).format(new Date(iso));
}

function initials(name: string): string {
  return name
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((p) => p[0]!.toUpperCase())
    .join("");
}

const FINDING_LABEL: Record<string, string> = {
  water: "ውሃ",
  walls: "ግድግዳ",
  roof: "ጣሪያ",
  lease_document: "የሊዝ ሰነድ",
};

function findingLabel(item: string): string {
  return FINDING_LABEL[item] ?? item.replace(/_/g, " ");
}

function FindingGlyph({ result }: { result: string }) {
  if (result === "fail") {
    return (
      <svg className="check-glyph check-glyph--fail" width="14" height="14" viewBox="0 0 12 12" fill="none" aria-hidden="true">
        <path d="M3 3l6 6M9 3l-6 6" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
      </svg>
    );
  }
  if (result === "na") {
    return (
      <svg className="check-glyph check-glyph--na" width="14" height="14" viewBox="0 0 12 12" fill="none" aria-hidden="true">
        <path d="M2.5 6h7" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
      </svg>
    );
  }
  return (
    <svg className="check-glyph check-glyph--pass" width="14" height="14" viewBox="0 0 12 12" fill="none" aria-hidden="true">
      <path d="M2.2 6.4l2.4 2.4 5.2-5.6" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
    </svg>
  );
}

export default async function ListingPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const listing = await getListing(id);
  if (!listing) notFound();

  const evidence = listing.badge ? await getEvidence(listing.badge.reference_no!) : null;
  const findings = evidence?.checklist ?? [];
  const limitations = evidence?.limitations ?? [];

  return (
    <article>
      <nav className="small" aria-label="Breadcrumb">
        <Link href={`/browse?vertical=${listing.vertical}`}>← {VERTICAL_LABELS[listing.vertical].am}</Link>
      </nav>

      <header className="detail-head" style={{ marginTop: "var(--space-4)" }}>
        <VerificationBadge
          badge={listing.badge}
          issue={listing.badgeIssue}
          evidenceHref={listing.badge ? "#evidence" : undefined}
          size="inline"
        />
        <h1 className="detail-title">{listing.title}</h1>
        <div className="detail-price">
          <span className="price" style={{ fontSize: 30 }}>
            {formatEtb(listing.priceEtb)}
          </span>
          <span className="price-unit">{VERTICAL_LABELS[listing.vertical].unit}</span>
        </div>
        <p className="muted" style={{ margin: 0 }}>
          {listing.subCity} · {VERTICAL_LABELS[listing.vertical].am}
          {listing.bedrooms ? ` · ${listing.bedrooms} መኝታ ቤት` : ""}
          {listing.furnished === true ? " · የተገጠመ" : ""}
          {listing.leaseYearsRemaining ? ` · ${listing.leaseYearsRemaining} ዓመት ሊዝ` : ""}
        </p>
      </header>

      <div className="detail-columns">
        <div>
          {listing.description && (
            <section className="panel" style={{ marginBottom: "var(--space-6)" }} aria-labelledby="about-title">
              <h2 id="about-title" className="panel-kicker">
                ስለ ንብረቱ
              </h2>
              <p style={{ margin: 0 }}>{listing.description}</p>
            </section>
          )}

          {/* Show-the-money block (doc 03 R2, §4). A fee discovered later that was
              not in this block is a P0 product bug, so the lines come from stored
              attributes and nothing is estimated here. */}
          {listing.allIn && (
            <section className="panel" style={{ marginBottom: "var(--space-6)" }} aria-labelledby="cost-title">
              <h2 id="cost-title" className="panel-kicker">
                በመጀመሪያ የሚከፈል
              </h2>
              <p className="price latin" style={{ margin: "0 0 var(--space-3)", fontSize: 26 }}>
                {formatEtb(listing.allIn.total)}
              </p>
              <ul style={{ listStyle: "none", margin: 0, padding: 0, display: "grid", gap: "var(--space-2)" }}>
                {listing.allIn.lines.map((l) => (
                  <li
                    key={l.label}
                    className="latin"
                    style={{
                      display: "flex",
                      justifyContent: "space-between",
                      gap: "var(--space-4)",
                      fontSize: "var(--text-body-s)",
                      borderTop: "1px solid var(--border-200)",
                      paddingTop: "var(--space-2)",
                    }}
                  >
                    <span className="muted">{l.label}</span>
                    <b style={{ fontVariantNumeric: "tabular-nums" }}>{formatEtb(l.amount)}</b>
                  </li>
                ))}
              </ul>
              <p className="small muted latin" style={{ marginTop: "var(--space-3)", marginBottom: 0 }}>
                Monthly rent is separate. Utility figures are the lister’s estimate, not a bill.
              </p>
            </section>
          )}

          {/* Evidence sheet — doc 03 §4 signature pattern, in the doc's order. */}
          <section id="evidence" aria-labelledby="evidence-title" className="panel evidence-sheet">
            <div className="evidence-head">
              <div>
                <h2 id="evidence-title">ማስረጃ</h2>
                <p className="small muted" style={{ margin: 0 }}>
                  ይህ ማህተም እንዴት እንደተፈጠረ — ሙሉው መዝገብ።
                </p>
              </div>
              {evidence?.reference_no && <span className="evidence-ref">{evidence.reference_no}</span>}
            </div>

            {listing.badge && evidence ? (
              <>
                <div className="step">
                  <span className="step-num" aria-hidden="true">
                    1
                  </span>
                  <div>
                    <h3>ምን ተመረመረ</h3>
                    <ul className="checklist">
                      {findings.map((f, i) => (
                        <li key={`${f.item}-${i}`}>
                          <FindingGlyph result={f.result} />
                          <span>{findingLabel(f.item)}</span>
                          {f.note && <span className="muted small">— {f.note}</span>}
                        </li>
                      ))}
                    </ul>
                  </div>
                </div>

                <div className="step">
                  <span className="step-num" aria-hidden="true">
                    2
                  </span>
                  <div>
                    <h3>ማን መረመረ</h3>
                    <div className="verifier">
                      <span className="verifier-initials" aria-hidden="true">
                        {initials(evidence.assigned_to_name_snapshot ?? "")}
                      </span>
                      <div>
                        <div className="verifier-name">{evidence.assigned_to_name_snapshot}</div>
                        <div className="verifier-role latin" lang="en">
                          WolloNet field verifier
                          {evidence.type ? ` · ${evidence.type.replace(/_/g, " ")}` : ""}
                        </div>
                      </div>
                    </div>
                  </div>
                </div>

                <div className="step">
                  <span className="step-num" aria-hidden="true">
                    3
                  </span>
                  <div>
                    <h3>መቼ</h3>
                    <dl className="dates">
                      <div>
                        <dt>የተመረመረበት</dt>
                        <dd>{fmtDate(evidence.performed_at!)}</dd>
                      </div>
                      <div>
                        <dt>የሚያልቅበት</dt>
                        <dd>{fmtDate(evidence.expires_at!)}</dd>
                      </div>
                    </dl>
                  </div>
                </div>

                <div className="step">
                  <span className="step-num" aria-hidden="true">
                    4
                  </span>
                  <div>
                    <h3>ሰነድ</h3>
                    {evidence.report_url ? (
                      <a className="doc-link" href={evidence.report_url} target="_blank" rel="noopener noreferrer">
                        ሪፖርቱን ይክፈቱ (PDF)
                      </a>
                    ) : (
                      <p className="small muted" style={{ margin: 0 }}>
                        የጽሑፍ ሪፖርት አልተያያዘም። የማጣቀሻ ቁጥሩ <b className="latin">{evidence.reference_no}</b> ነው — ይጠብቁት።{" "}
                        <span lang="en">No PDF attached; quote the reference number above.</span>
                      </p>
                    )}
                  </div>
                </div>

                {/* Doc 03 §4: "the most trust-building element in the entire product." */}
                <div className="step">
                  <span className="step-num" aria-hidden="true">
                    5
                  </span>
                  <div>
                    <h3>ምን አልተመረመረም</h3>
                    {limitations.length > 0 ? (
                      <ul className="limits">
                        {limitations.map((l, i) => (
                          <li key={i}>
                            <span aria-hidden="true">—</span>
                            <span>{l.limitation}</span>
                          </li>
                        ))}
                      </ul>
                    ) : (
                      <p className="limits--empty" style={{ margin: 0 }}>
                        ገዳቢው ዝርዝር አልተመዘገበም።{" "}
                        <span lang="en">No limitation list was recorded for this check.</span>
                      </p>
                    )}
                  </div>
                </div>
              </>
            ) : listing.badgeIssue === "expired" ? (
              <p className="notice">
                ማረጋገጫው አልፎበታል።{" "}
                <span lang="en">This listing’s verification has expired and is not being displayed as verified.</span>
              </p>
            ) : listing.badgeIssue === "mismatch" ? (
              <p className="notice">
                የማስረጃው መረጃ አይገናኝም።{" "}
                <span lang="en">The listing points at a verification record that does not match. Not shown as verified.</span>
              </p>
            ) : (
              <p className="muted" style={{ margin: 0 }}>
                ይህ ንብረት አልተረጋገጠም። <span lang="en">This listing is unverified — there is no evidence to show, and we will not invent one.</span>
              </p>
            )}
            <div className="evidence-foot" aria-hidden="true">
              <TibebBand height={18} opacity={0.35} />
            </div>
          </section>
        </div>

        <aside>
          {/* Honest enquiry (doc 03 §4, "anti-Zillow"): name the recipient, promise
              no onward sale. The name is the lister; where the listing does not
              carry an owner name we say so rather than inventing "our team". */}
          <section className="panel" aria-labelledby="enquiry-title">
            <h2 id="enquiry-title" style={{ fontSize: "var(--text-h2)" }}>
              ጥያቄ ይላኩ
            </h2>
            <p className="small muted">
              ይህ ጥያቄ ወደ ንብረቱ ባለቤት ይሄዳል። ጥያቄዎን ከሌሎች ወኪሎች ጋር አንሸጥም።
            </p>
            <p className="small latin" lang="en" style={{ color: "var(--ink-600)" }}>
              This goes to the person who listed it. We do not sell your enquiry to other agents.
            </p>
            <a className="doc-link" href="tel:+251910000000" style={{ width: "100%", justifyContent: "center", marginTop: "var(--space-2)" }}>
              ይደውሉ · +251 91 000 0000
            </a>
          </section>
        </aside>
      </div>
    </article>
  );
}
