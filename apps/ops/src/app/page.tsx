import Link from "next/link";
import { loadQueue, slaState, type QueueItem } from "@/lib/queue";

export const dynamic = "force-dynamic";

// The console has no auth UI yet (that is Gate 2's phone OTP, still blocked on the
// owner's provider key). Until then an operator pastes a token, which is honest
// about the fact that this surface is not yet safe to expose. When auth lands this
// becomes a server-side session read and the token field disappears.

const SLA_LABEL: Record<QueueItem["slaState"], string> = {
  breaching: "Breaching",
  approaching: "Approaching",
  cold: "Cold",
};

/** Small, honest state chip. Colour is never the only signal — each has a label. */
function SlaChip({ state }: { state: QueueItem["slaState"] }) {
  const colour =
    state === "breaching" ? "var(--danger-red)" : state === "approaching" ? "var(--warning-text)" : "var(--ink-600)";
  return (
    <span
      style={{
        display: "inline-flex",
        alignItems: "center",
        gap: 6,
        fontFamily: "var(--font-latin)",
        fontSize: 11.5,
        fontWeight: 600,
        letterSpacing: "0.03em",
        color: colour,
        border: `1px solid ${colour}`,
        borderRadius: "var(--radius-pill)",
        padding: "2px 8px",
        whiteSpace: "nowrap",
      }}
    >
      <span
        aria-hidden="true"
        style={{ width: 6, height: 6, borderRadius: "50%", background: colour, flex: "none" }}
      />
      {SLA_LABEL[state]}
    </span>
  );
}

export default function QueuePage() {
  return (
    <>
      <header className="page-head">
        <span className="kicker">Operations</span>
        <h1>Verification queue</h1>
        <p className="lede">
          In-flight verifications, worst SLA first. A badge cannot be issued from anywhere else —
          this screen calls <code>issue_verification()</code>, which re-checks your staff role in
          the database and refuses a service key outright.
        </p>
      </header>

      <section className="panel" aria-labelledby="session-title">
        <div className="panel-head">
          <h2 id="session-title">Session</h2>
        </div>
        <p className="lede" style={{ marginBottom: 12 }}>
          The console needs a staff Supabase session. Gate 2 (phone OTP) is still blocked on the
          SMS provider key, so there is no sign-in form yet — <Link href="/issue">Issue verification</Link>{" "}
          takes a pasted token while that is true.
        </p>
        <div className="callout callout--refuse">
          <div>
            <strong>Not deployable until auth is wired.</strong> A form field holding a staff
            token is acceptable on a laptop and unacceptable on <code>ops.*</code>. See{" "}
            <code>docs/gate-4-ops-console.md</code>, section “Why this cannot ship without auth”.
          </div>
        </div>
      </section>

      <QueuePanel />
    </>
  );
}

/** Rendered server-side from the real view when a token is present in env. */
function QueuePanel() {
  const token = process.env.OPS_DEV_ACCESS_TOKEN;
  if (!token) {
    return (
      <section className="panel" aria-labelledby="queue-title">
        <div className="panel-head">
          <h2 id="queue-title">Queue</h2>
        </div>
        <div className="empty-state">
          <h3>Queue unavailable</h3>
          <p>
            No staff token is configured for this environment, so no queue was read. This is
            deliberate: an ops screen that renders an empty queue when it cannot authenticate is
            worse than one that says so, because an empty queue looks like good news.
          </p>
          <p style={{ marginTop: 8 }}>
            Set <code>OPS_DEV_ACCESS_TOKEN</code> locally to read the queue.
          </p>
        </div>
      </section>
    );
  }
  return <QueueTable token={token} />;
}

async function QueueTable({ token }: { token: string }) {
  const { items, needsMigration, error } = await loadQueue(token);

  if (needsMigration) {
    return (
      <section className="panel">
        <div className="callout callout--refuse">
          <div>
            The <code>ops_verification_queue</code> view is missing from this database. Apply
            migration <code>20261205001000_ops_queue.sql</code>. Not falling back to a raw table
            read — that would leak in-flight requests to whoever holds the page.
          </div>
        </div>
      </section>
    );
  }
  if (error) {
    return (
      <section className="panel">
        <div className="callout callout--refuse">
          <div>Queue read failed: {error}</div>
        </div>
      </section>
    );
  }
  if (items.length === 0) {
    return (
      <section className="panel">
        <div className="empty-state">
          <h3>Nothing in flight</h3>
          <p>Zero rows means zero rows — this was a real read, not a failure being hidden.</p>
        </div>
      </section>
    );
  }

  return (
    <section className="panel" aria-labelledby="queue-title">
      <div className="panel-head">
        <h2 id="queue-title">Queue</h2>
        <span className="bar-note" style={{ color: "var(--ink-600)" }}>
          {items.length} in flight
        </span>
      </div>
      <table className="table">
        <thead>
          <tr>
            <th>SLA</th>
            <th>Subject</th>
            <th>Type</th>
            <th>Status</th>
            <th className="num">Age</th>
            <th>Due</th>
          </tr>
        </thead>
        <tbody>
          {items.map((i) => (
            <tr key={i.id}>
              <td>
                <SlaChip state={i.slaState} />
              </td>
              <td>
                <div style={{ fontWeight: 600 }}>{i.subjectTitle ?? <span className="mono">{i.subjectId}</span>}</div>
                <div style={{ color: "var(--ink-600)", fontSize: 12 }}>{i.subjectType}</div>
              </td>
              <td className="latin">{i.type}</td>
              <td className="latin">{i.status}</td>
              <td className="num">{i.ageHours}h</td>
              <td className="num">{new Date(i.slaDueAt).toISOString().slice(0, 16).replace("T", " ")}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </section>
  );
}
