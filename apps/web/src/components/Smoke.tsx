// Tella smoke — the atmosphere over a Wollo town at dusk.
//
// Nine large, very soft radial gradients drifting at different speeds. Absolute
// and aria-hidden: it is weather, not content. It never sits under running text
// (the hero keeps its copy in .hero-content, which is opaque and stacked above).
//
// Why gradients rather than blurred paths: a convincing blur would be ~40 KB of
// path data and a filter that costs a real phone frames every scroll. Nine soft
// radial fills cost almost nothing and read as the same thing.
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
// Motion is slow and waits for the user to ask for it: the drift only runs under
// a hover-capable pointer and is disabled entirely under prefers-reduced-motion.

type Puff = {
  cx: number;
  cy: number;
  r: number;
  opacity: number;
  duration: number;
  delay: number;
  dx: number;
  tint: 0 | 1 | 2;
};

// Deterministic: the same page looks the same on every render and every deploy.
const PUFFS: Puff[] = [
  { cx: 6.6, cy: 25.8, r: 29.1, opacity: 0.5, duration: 36, delay: -11, dx: -6.6, tint: 0 },
  { cx: 28.7, cy: 25.0, r: 25.9, opacity: 0.42, duration: 36, delay: -2, dx: -6.8, tint: 1 },
  { cx: 55.0, cy: 31.0, r: 20.9, opacity: 0.55, duration: 27, delay: -7, dx: -4.2, tint: 2 },
  { cx: 74.2, cy: 25.4, r: 24.3, opacity: 0.48, duration: 29, delay: -17, dx: -4.5, tint: 0 },
  { cx: 100.4, cy: 24.8, r: 20.8, opacity: 0.38, duration: 38, delay: -13, dx: 4.9, tint: 1 },
  { cx: 11.4, cy: 62.3, r: 23.5, opacity: 0.45, duration: 40, delay: -2, dx: 5.1, tint: 2 },
  { cx: 34.0, cy: 66.8, r: 24.0, opacity: 0.6, duration: 28, delay: -13, dx: 3.6, tint: 0 },
  { cx: 53.9, cy: 58.5, r: 29.4, opacity: 0.52, duration: 36, delay: -26, dx: 4.4, tint: 1 },
  { cx: 75.8, cy: 64.0, r: 31.2, opacity: 0.4, duration: 28, delay: -8, dx: -3.2, tint: 2 },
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
        {/* Three tints so overlapping puffs do not simply add up: ink for body,
            brand-primary for cool shade, amber for the low warm light. */}
        <radialGradient id="smoke-0">
          <stop offset="0%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0.85 }} />
          <stop offset="55%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0.3 }} />
          <stop offset="100%" style={{ stopColor: "var(--surface-0)", stopOpacity: 0 }} />
        </radialGradient>
        <radialGradient id="smoke-1">
          <stop offset="0%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0.6 }} />
          <stop offset="55%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0.2 }} />
          <stop offset="100%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0 }} />
        </radialGradient>
        <radialGradient id="smoke-2">
          <stop offset="0%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0.34 }} />
          <stop offset="60%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0.1 }} />
          <stop offset="100%" style={{ stopColor: "var(--accent-amber)", stopOpacity: 0 }} />
        </radialGradient>
      </defs>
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
