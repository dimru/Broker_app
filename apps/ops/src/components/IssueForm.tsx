"use client";

import { useState } from "react";

type Result =
  | { kind: "idle" }
  | { kind: "ok"; verificationId: string }
  | { kind: "error"; code: string; message: string };

// The form posts to /api/issue (server route), never straight to PostgREST: the
// server route is where the input is validated again and where the token is used.
// Keeping the token out of the browser's request chain is the point.

export function IssueForm() {
  const [busy, setBusy] = useState(false);
  const [result, setResult] = useState<Result>({ kind: "idle" });
  const [checklist, setChecklist] = useState("water:pass:tank present\nwalls:pass");

  async function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setBusy(true);
    setResult({ kind: "idle" });

    const fd = new FormData(e.currentTarget);
    const items = checklist
      .split("\n")
      .map((l) => l.trim())
      .filter(Boolean)
      .map((l) => {
        const [item, res, ...note] = l.split(":");
        return { item: item?.trim(), result: (res?.trim() ?? "") as "pass" | "fail" | "na", note: note.join(":").trim() || undefined };
      });

    const res = await fetch("/api/issue", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        token: fd.get("token"),
        subjectId: fd.get("subjectId"),
        subjectType: fd.get("subjectType"),
        type: fd.get("type"),
        verifierId: fd.get("verifierId"),
        validForDays: Number(fd.get("validForDays")),
        costEtb: fd.get("costEtb") ? Number(fd.get("costEtb")) : null,
        checklist: items,
        limitations: String(fd.get("limitations") ?? "")
          .split("\n")
          .map((s) => s.trim())
          .filter(Boolean)
          .map((limitation) => ({ limitation })),
      }),
    });
    const body = await res.json();
    setBusy(false);
    setResult(body.ok ? { kind: "ok", verificationId: body.verificationId } : { kind: "error", code: body.code, message: body.message });
  }

  return (
    <form onSubmit={onSubmit}>
      <label className="field" htmlFor="token">
        <span>Staff access token — never stored</span>
        <input id="token" name="token" type="password" required autoComplete="off" placeholder="paste access token" />
      </label>

      <div className="grid-3" style={{ marginTop: "var(--space-3)" }}>
        <label className="field" htmlFor="subjectId">
          <span>Subject id</span>
          <input id="subjectId" name="subjectId" required defaultValue="b0000000-0000-4000-8000-000000000003" />
        </label>
        <label className="field" htmlFor="subjectType">
          <span>Subject type</span>
          <select id="subjectType" name="subjectType" defaultValue="listing">
            {["listing", "property", "vehicle", "agent", "org", "user"].map((s) => (
              <option key={s} value={s}>{s}</option>
            ))}
          </select>
        </label>
        <label className="field" htmlFor="type">
          <span>Verification type</span>
          <select id="type" name="type" defaultValue="condition_report">
            {["id", "agent_licence", "title_search", "condition_report", "vehicle_inspection", "business"].map((s) => (
              <option key={s} value={s}>{s}</option>
            ))}
          </select>
        </label>
      </div>

      <div className="grid-3" style={{ marginTop: "var(--space-3)" }}>
        <label className="field" htmlFor="verifierId">
          <span>Verifier user id — the named human on the badge</span>
          <input id="verifierId" name="verifierId" required defaultValue="a0000000-0000-4000-8000-000000000003" />
        </label>
        <label className="field" htmlFor="validForDays">
          <span>Valid for (days, 1–365)</span>
          <input id="validForDays" name="validForDays" type="number" min={1} max={365} defaultValue={90} required />
        </label>
        <label className="field" htmlFor="costEtb">
          <span>Cost (ETB, optional)</span>
          <input id="costEtb" name="costEtb" type="number" min={0} step={50} defaultValue={750} />
        </label>
      </div>

      <div className="grid-2" style={{ marginTop: "var(--space-3)" }}>
        <label className="field" htmlFor="checklist">
          <span>Checklist — item:result:note per line (pass | fail | na)</span>
          <textarea id="checklist" value={checklist} onChange={(e) => setChecklist(e.target.value)} required />
        </label>
        <label className="field" htmlFor="limitations">
          <span>Limitations — one per line (what this did NOT check)</span>
          <textarea id="limitations" name="limitations" defaultValue="no structural survey" />
        </label>
      </div>

      <div style={{ marginTop: "var(--space-4)", display: "flex", alignItems: "center", gap: "var(--space-3)" }}>
        <button type="submit" disabled={busy}>{busy ? "Issuing…" : "Issue verification"}</button>
        <span style={{ color: "var(--ink-600)", fontSize: 12.5 }}>
          Refused in the database if the checklist is empty, the verifier is unnamed, or the
          subject already has a live verification.
        </span>
      </div>

      {result.kind === "ok" && (
        <div className="result result--ok">
          <strong>Issued.</strong> Verification <code>{result.verificationId}</code> — the subject
          now carries a badge backed by this row, and there is one audit entry.
        </div>
      )}
      {result.kind === "error" && (
        <div className="result result--err">
          <strong>Refused</strong> — <code>{result.code}</code>
          <div className="result-detail">{result.message}</div>
        </div>
      )}
    </form>
  );
}
