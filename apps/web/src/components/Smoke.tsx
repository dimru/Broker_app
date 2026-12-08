// Tella smoke — the atmosphere over a Wollo town at dusk.
//
// A tella house is never still: there is a low column off the still, a warm haze
// at the door, and thicker cloud where the room is busiest. This is drawn as three
// layers rather than one so the plate reads as smoke at a glance and not as a
// dark photograph with a lamp in it:
//
//   1. haze   — one wide soft wash, always present, the body of the cloud.
//   2. plumes — a dozen large gradients at different depths, drifting.
//   3. wisp   — a thin bright ribbon through the middle, the lit edge of steam.
//
// Cost: sixteen gradients, no filters, no bitmaps. A blurred path version of this
// would be ~40 KB of geometry and a per-frame filter collapse on a cheap phone;
// soft radial fills look the same and cost nothing.
//
// The tints are LIGHT (surface-0 and amber) because the plate is dark. Smoke in
// ink on a white plate is invisible — the first version proved it.
//
// IMPORTANT — the gradients are painted through `style`, never through SVG
// presentation attributes. `stopColor="var(--surface-0)"` works in Chromium and
// quietly fails in Safari, where the attribute is invalid, the stop falls back to
// BLACK, and the smoke becomes the same colour as the dark plate: invisible on
// every iPhone. A `var()` is only reliably substituted in a style declaration.
// The test beside this component (tests/smoke-tints.test.mjs) keeps it that way.
//
// Motion is slow and waits for the user: the drift only runs under a hover-capable
// pointer, and is disabled entirely under prefers-reduced-motion.

type Puff = {
  cx: number;
  cy: number;
  r: number;
  opacity: number;
  duration: number;
  delay: number;
  dx: number;
  /** 0 = white body · 1 = amber light · 2 = deep warm · 3 = thin lit wisp */
  tint: 0 | 1 | 2 | 3;
};

// Deterministic: the same page looks the same on every render and every deploy.
// Read as a composition, not a list — the heavy cloud sits low and centre-left,
// the light comes from the right, and the top-left corner is left open so the
// headline above the plate stays quiet.
const PUFFS: Puff[] = [
  // upper band — thin and far away
  { cx: 18, cy: 12, r: 26, opacity: 0.3, duration: 44, delay: -9, dx: -5.2, tint: 0 },
  { cx: 61, cy: 8, r: 22, opacity: 0.24, duration: 51, delay: -21, dx: 4.1, tint: 1 },
  { cx: 96, cy: 18, r: 25, opacity: 0.28, duration: 39, delay: -14, dx: -3.8, tint: 2 },
  // the body of the cloud
  { cx: 8, cy: 42, r: 34, opacity: 0.62, duration: 37, delay: -11, dx: -6.6, tint: 0 },
  { cx: 31, cy: 36, r: 31, opacity: 0.52, duration: 33, delay: -3, dx: -5.4, tint: 1 },
  { cx: 57, cy: 44, r: 30, opacity: 0.6, duration: 29, delay: -17, dx: 4.6, tint: 2 },
  { cx: 84, cy: 34, r: 27, opacity: 0.42, duration: 35, delay: -7, dx: 5.2, tint: 1 },
  { cx: 112, cy: 52, r: 30, opacity: 0.5, duration: 41, delay: -25, dx: -4.4, tint: 0 },
  // the dense base — where the room is
  { cx: 14, cy: 76, r: 38, opacity: 0.66, duration: 31, delay: -5, dx: 5.0, tint: 1 },
  { cx: 41, cy: 84, r: 36, opacity: 0.72, duration: 27, delay: -19, dx: 3.8, tint: 0 },
  { cx: 68, cy: 74, r: 34, opacity: 0.58, duration: 34, delay: -12, dx: -4.9, tint: 2 },
  { cx: 95, cy: 86, r: 38, opacity: 0.62, duration: 30, delay: -27, dx: 4.2, tint: 1 },
  { cx: 124, cy: 72, r: 32, opacity: 0.46, duration: 38, delay: -2, dx: -3.6, tint: 0 },
  // thin lit wisps, drawn last so they read on top
  { cx: 47, cy: 30, r: 17, opacity: 0.5, duration: 23, delay: -6, dx: 3.1, tint: 3 },
  { cx: 78, cy: 58, r: 15, opacity: 0.44, duration: 26, delay: -16, dx: -2.8, tint: 3 },
  { cx: 24, cy: 60, r: 19, opacity: 0.4, duration: 24, delay: -22, dx: 2.6, tint: 3 },
];

export function Smoke({ className }: { className?: string }) {
  return (
    <svg
      className={className}
      viewBox="0 0 200 110"
      preserveAspectRatio="xMidYMid slice"
      aria-hidden="true"
      focusable="false"
    >
      <defs>
        {/* A wide wash under everything: this is the cloud's body, and it is what
            makes the plate read as smoke even when no puff is centred in view. */}
        <radialGradient id="smoke-wash" cx="38%" cy="74%" r="78%">
          <stop offset="0%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0.16 }} />
          <stop offset="55%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0.07 }} />
          <stop offset="100%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0 }} />
        </radialGradient>
        {/* Four tints so overlapping puffs do not simply add up: white body,
            warm light, deep shade, and a brighter wisp. */}
        <radialGradient id="smoke-0">
          <stop offset="0%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0.9 }} />
          <stop offset="50%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0.36 }} />
          <stop offset="100%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0 }} />
        </radialGradient>
        <radialGradient id="smoke-1">
          <stop offset="0%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0.78 }} />
          <stop offset="52%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0.3 }} />
          <stop offset="100%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0 }} />
        </radialGradient>
        {/* Deep warm shade. Deliberately NOT the tibeb yarns: those are decoration
            of the weave and nothing else, and a red cloud would blur that line. */}
        <radialGradient id="smoke-2">
          <stop offset="0%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0.42 }} />
          <stop offset="55%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0.18 }} />
          <stop offset="100%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0 }} />
        </radialGradient>
        <radialGradient id="smoke-3">
          <stop offset="0%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0.62 }} />
          <stop offset="45%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0.2 }} />
          <stop offset="100%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0 }} />
        </radialGradient>
      </defs>

      <rect x="0" y="0" width="200" height="110" fill="url(#smoke-wash)" className="smoke-wash" />

      {PUFFS.map((p, i) => (
        <circle
          key={i}
          className="smoke-puff"
          cx={p.cx}
          cy={p.cy}
          r={p.r}
          fill={`url(#smoke-${p.tint})`}
          opacity={p.opacity}
          style={
            {
              "--dur": `${p.duration}s`,
              "--delay": `${p.delay}s`,
              "--dx": `${p.dx}`,
            } as React.CSSProperties
          }
        />
      ))}
    </svg>
  );
}
