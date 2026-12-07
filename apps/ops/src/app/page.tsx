import Link from "next/link";
import { loadQueue, type QueueItem } from "@/lib/queue";

export const dynamic = "force-dynamic";

// The console has no auth UI yet (that is Gate 2's phone OTP, still blocked on the
// owner's provider key). Until then an operator pastes a token, which is honest
// about the fact that this surface is not yet safe to expose. When auth lands this
// becomes a server-side session read and the token field disappears.

const SLA_COPY: Record<QueueItem["slaState"], string> = {
  breaching: "breaching",
  approaching: "approaching",
  cold: "cold",
};

export default function QueuePage() {
  return (
    <>
      <h1>Verification queue</h1>
      <p className="lede">
        In-flight verifications, worst SLA first. A badge cannot be issued from anywhere
        else — this screen calls <code>issue_verification()</code>, which re-checks your
        staff role in the database.
      </p>

      <div className="panel">
        <strong>Signed in as</strong>
        <p className="lede" style={{ margin: "8px 0 0" }}>
          The ops console requires a staff Supabase session. Gate 2 (phone OTP) is still
          blocked on the SMS provider key, so there is no sign-in form yet — see{" "}
          <Link href="/issue">Issue verification</Link> for how a staff token is supplied
          while that is true.
        </p>
        <p className="notice">
          This page is intentionally <strong>not deployable</strong> until auth is wired:
          see <code>docs/gate-4-ops-console.md</code> — section "Why this cannot ship without auth".
        </p>
      </div>

      <QueuePreview />
    </>
  );
}

/** Rendered server-side from the real view when a token is present in env. */
function QueuePreview() {
  const token = process.env.OPS_DEV_ACCESS_TOKEN;
  if (!token) {
    return (
      <div className="panel">
        <h2 style={{ marginTop: 0 }}>Queue unavailable</h2>
        <p className="lede" style={{ marginBottom: 0 }}>
          No staff token configured for this environment, so no queue was read. This is
          deliberate: an ops screen that renders an empty queue when it cannot authenticate
          is worse than one that says so, because an empty queue looks like good news.
        </p>
      </div>
    );
  }
  return <QueueTable token={token} />;
}

async function QueueTable({ token }: { token: string }) {
  const { items, needsMigration, error } = await loadQueue(token);

  if (needsMigration) {
    return (
      <div className="panel">
        <p className="notice">
          The <code>ops_verification_queue</code> view is missing from this database. Apply
          migration <code>20261205001000_ops_queue.sql</code>. Not falling back to a raw
          table read — that would leak in-flight requests.
        </p>
      </div>
    );
  }
  if (error) {
    return (
      <div className="panel">
        <p className="notice notice-bad">Queue read failed: {error}</p>
      </div>
    );
  }
  if (items.length === 0) {
    return (
      <div className="panel">
        <p className="lede" style={{ marginBottom: 0 }}>
          No in-flight verifications. (Zero rows means zero rows — this was a real read.)
        </p>
      </div>
    );
  }

  return (
    <div className="panel">
      <table>
        <thead>
          <tr>
            <th>SLA</th>
            <th>Subject</th>
            <th>Type</th>
            <th>Status</th>
            <th>Age</th>
            <th>Due</th>
          </tr>
        </thead>
        <tbody>
          {items.map((i) => (
            <tr key={i.id}>
              <td>
                <span className={`pill pill-${i.slaState}`}>{SLA_COPY[i.slaState]}</span>
              </td>
              <td>
                {i.subjectTitle ?? <span className="mono">{i.subjectId}</span>}
                <br />
                <span className="mono" style={{ color: "var(--ink-600)" }}>
                  {i.subjectType}
                </span>
              </td>
              <td>{i.type}</td>
              <td>{i.status}</td>
              <td>{i.ageHours}h</td>
              <td className="mono">{new Date(i.slaDueAt).toISOString().slice(0, 16).replace("T", " ")}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
