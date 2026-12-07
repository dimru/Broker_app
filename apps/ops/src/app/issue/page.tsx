import { IssueForm } from "@/components/IssueForm";

export const dynamic = "force-dynamic";

export default function IssuePage() {
  return (
    <>
      <header className="page-head">
        <span className="kicker">Operations</span>
        <h1>Issue a verification</h1>
        <p className="lede">
          The only way a green seal is created. The form refuses to submit without a checklist,
          because a badge with no findings is not a verification — and the database refuses the
          same thing independently.
        </p>
      </header>

      <section className="panel" aria-labelledby="token-title">
        <div className="panel-head">
          <h2 id="token-title">Staff token</h2>
        </div>
        <p className="lede" style={{ marginBottom: 16 }}>
          The call runs as <em>you</em>, not as the service key: <code>issue_verification()</code>{" "}
          begins with <code>is_staff()</code>, which reads <code>auth.uid()</code>. A service-key
          call has no <code>sub</code> and is rejected — verified on staging (see{" "}
          <code>tests/badge-integrity.live.mjs</code>). So the console needs your access token
          until the sign-in flow exists.
        </p>
        <IssueForm />
      </section>

      <section className="panel" aria-labelledby="outcomes-title">
        <div className="panel-head">
          <h2 id="outcomes-title">What the database will do with this</h2>
        </div>
        <table className="table">
          <thead>
            <tr>
              <th>Situation</th>
              <th>Result</th>
            </tr>
          </thead>
          <tbody>
            <tr><td>Not staff</td><td className="mono">42501 not_staff</td></tr>
            <tr><td>Subject already has a live verification</td><td className="mono">23505 already_verified</td></tr>
            <tr><td>Subject is a Tier B listing</td><td className="mono">23514 tier_b_cannot_be_verified</td></tr>
            <tr><td>Verifier has no name on file</td><td className="mono">22023 a badge must name a person</td></tr>
            <tr><td>Valid-for outside 1–365 days</td><td className="mono">22023 invalid_argument</td></tr>
            <tr><td>Happy path</td><td>verification + badge fields + audit row, one transaction</td></tr>
          </tbody>
        </table>
      </section>
    </>
  );
}
