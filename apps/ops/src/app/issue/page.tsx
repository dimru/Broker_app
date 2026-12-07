import { IssueForm } from "@/components/IssueForm";

export const dynamic = "force-dynamic";

export default function IssuePage() {
  return (
    <>
      <h1>Issue a verification</h1>
      <p className="lede">
        This is the only way a green seal is created. The form refuses to submit without a
        checklist, because a badge with no findings is not a verification — and the database
        refuses the same thing independently.
      </p>

      <div className="panel">
        <h2 style={{ marginTop: 0 }}>Staff token</h2>
        <p className="lede">
          The call runs as <em>you</em>, not as the service key: <code>issue_verification()</code>{" "}
          begins with <code>is_staff()</code>, which reads <code>auth.uid()</code>. A service-key
          call has no <code>sub</code> and is rejected — verified on staging (see{" "}
          <code>tests/badge-integrity.live.mjs</code>). So the console needs your access token
          until the sign-in flow exists.
        </p>
        <IssueForm />
      </div>

      <div className="panel">
        <h2 style={{ marginTop: 0 }}>What the database will do with this</h2>
        <table>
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
      </div>
    </>
  );
}
