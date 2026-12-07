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
      <label htmlFor="token">Staff access token (never stored)</label>
      <input id="token" name="token" type="password" required autoComplete="off" placeholder="paste access token" />

      <div className="row">
        <div>
          <label htmlFor="subjectId">Subject id</label>
          <input id="subjectId" name="subjectId" required defaultValue="b0000000-0000-4000-8000-000000000003" />
        </div>
        <div>
          <label htmlFor="subjectType">Subject type</label>
          <select id="subjectType" name="subjectType" defaultValue="listing">
            {["listing", "property", "vehicle", "agent", "org", "user"].map((s) => (
              <option key={s} value={s}>{s}</option>
            ))}
          </select>
        </div>
        <div>
          <label htmlFor="type">Verification type</label>
          <select id="type" name="type" defaultValue="condition_report">
            {["id", "agent_licence", "title_search", "condition_report", "vehicle_inspection", "business"].map((s) => (
              <option key={s} value={s}>{s}</option>
            ))}
          </select>
        </div>
      </div>

      <div className="row">
        <div>
          <label htmlFor="verifierId">Verifier user id (the named human on the badge)</label>
          <input id="verifierId" name="verifierId" required defaultValue="a0000000-0000-4000-8000-000000000003" />
        </div>
        <div>
          <label htmlFor="validForDays">Valid for (days, 1–365)</label>
          <input id="validForDays" name="validForDays" type="number" min={1} max={365} defaultValue={90} required />
        </div>
        <div>
          <label htmlFor="costEtb">Cost (ETB, optional)</label>
          <input id="costEtb" name="costEtb" type="number" min={0} step={50} defaultValue={750} />
        </div>
      </div>

      <label htmlFor="checklist">Checklist — one per line: item:result:note (result = pass | fail | na)</label>
      <textarea id="checklist" value={checklist} onChange={(e) => setChecklist(e.target.value)} required />

      <label htmlFor="limitations">Limitations — one per line (what this did NOT check)</label>
      <textarea id="limitations" name="limitations" defaultValue="no structural survey" />

      <p style={{ marginTop: "var(--space-4)" }}>
        <button type="submit" disabled={busy}>{busy ? "Issuing…" : "Issue verification"}</button>
      </p>

      {result.kind === "ok" && (
        <p className="notice" style={{ borderLeftColor: "var(--ink-900)" }}>
          Issued. Verification <code>{result.verificationId}</code> — the listing now carries a
          badge backed by this row.
        </p>
      )}
      {result.kind === "error" && (
        <p className="notice notice-bad">
          Refused — <code>{result.code}</code>: {result.message}
        </p>
      )}
    </form>
  );
}
