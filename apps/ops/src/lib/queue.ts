// The verification queue: what ops needs to work through, ordered by SLA risk
// (doc 02 J4: "inbox sorted by SLA risk — red breaching / amber approaching /
// grey cold"). This is the console's home screen.
//
// Runs as the staff user's token, so RLS decides what is visible. `verifications`
// grants SELECT to authenticated and public policy only exposes `passed`; staff
// therefore need their own read path. Rather than widen the policy (which would
// leak in-flight requests to every customer), the query goes through a
// security-definer view that checks is_staff() — see the migration.
//
// In this slice the view does not exist yet, so the function detects its absence
// and returns `needsMigration: true` rather than silently returning an empty queue.
// An empty queue that looks healthy is the worst possible failure for an ops screen.

export type QueueItem = {
  id: string;
  subjectType: string;
  subjectId: string;
  subjectTitle: string | null;
  type: string;
  status: "requested" | "queued" | "in_progress";
  slaDueAt: string;
  slaState: "breaching" | "approaching" | "cold";
  ageHours: number;
};

export type QueueResult = {
  items: QueueItem[];
  needsMigration: boolean;
  error: string | null;
};

const APPROACHING_MS = 4 * 3600 * 1000;

export function slaState(dueAt: string, now: Date = new Date()): "breaching" | "approaching" | "cold" {
  const due = new Date(dueAt).getTime();
  const remaining = due - now.getTime();
  if (remaining <= 0) return "breaching";
  if (remaining <= APPROACHING_MS) return "approaching";
  return "cold";
}

export async function loadQueue(accessToken: string): Promise<QueueResult> {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
  const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? "";
  if (!url || !anon || !accessToken) {
    return { items: [], needsMigration: false, error: "not_configured" };
  }

  // The view is explicit about what ops may see; a missing view is PGRST205.
  const res = await fetch(
    `${url}/rest/v1/ops_verification_queue?select=*&order=sla_due_at.asc`,
    { headers: { apikey: anon, Authorization: `Bearer ${accessToken}` } },
  );

  if (!res.ok) {
    const body = await res.json().catch(() => ({}));
    const code = (body as { code?: string }).code;
    if (code === "PGRST205" || res.status === 404) {
      return { items: [], needsMigration: true, error: null };
    }
    return { items: [], needsMigration: false, error: (body as { message?: string }).message ?? res.statusText };
  }

  const rows = (await res.json()) as Array<Record<string, unknown>>;
  const now = new Date();
  return {
    items: rows.map((r) => {
      const dueAt = String(r.sla_due_at);
      return {
        id: String(r.id),
        subjectType: String(r.subject_type),
        subjectId: String(r.subject_id),
        subjectTitle: (r.subject_title as string | null) ?? null,
        type: String(r.type),
        status: r.status as QueueItem["status"],
        slaDueAt: dueAt,
        slaState: slaState(dueAt, now),
        ageHours: Math.round(((now.getTime() - new Date(String(r.created_at)).getTime()) / 36e5) * 10) / 10,
      };
    }),
    needsMigration: false,
    error: null,
  };
}
