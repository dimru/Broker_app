// Server route: the only place a staff token is used, and it is never logged,
// stored, or echoed back. Validation runs here as well as in the client so a
// hand-rolled POST cannot skip it.

import { NextResponse } from "next/server";
import { issueVerification, validateIssue, type IssueInput } from "@/lib/issue";

export async function POST(req: Request) {
  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return NextResponse.json({ ok: false, code: "bad_json", message: "body must be JSON" }, { status: 400 });
  }

  const token = typeof body.token === "string" ? body.token : "";
  if (!token) {
    return NextResponse.json({ ok: false, code: "no_token", message: "a staff access token is required" }, { status: 401 });
  }

  const input: IssueInput = {
    subjectId: String(body.subjectId ?? ""),
    subjectType: body.subjectType as IssueInput["subjectType"],
    type: body.type as IssueInput["type"],
    verifierId: String(body.verifierId ?? ""),
    validForDays: Number(body.validForDays),
    checklist: (body.checklist as IssueInput["checklist"]) ?? [],
    limitations: (body.limitations as IssueInput["limitations"]) ?? [],
    costEtb: body.costEtb == null ? null : Number(body.costEtb),
    reportUrl: (body.reportUrl as string | null) ?? null,
  };

  const bad = validateIssue(input);
  if (bad) {
    return NextResponse.json({ ok: false, code: "invalid_input", message: bad }, { status: 400 });
  }

  const out = await issueVerification(input, token);
  return NextResponse.json(out, { status: out.ok ? 200 : 403 });
}
