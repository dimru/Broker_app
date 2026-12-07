// Tibeb — the woven border on Ethiopian cloth — as geometry and motion.
//
// Two components, because the motif works at two scales:
//
//   <TibebBand>  a repeating frieze, used as a structural rule (hero, page foot,
//                evidence sheet) and now as the animated header/footer band.
//   <TibebMark>  one lozenge with a cross, the same figure as a single lockup.
//
// COLOUR RULE (packages/tokens/tokens.json → semantic_rules.tibeb):
// yarns are decoration only. They never encode state, money or trust, and never
// sit on the seal. scripts/check-web-tokens.mjs fails the build if a yarn hex
// appears outside a selector whose name contains "tibeb".
//
// Continuity across the tile edge is the whole game: a motif that does not line up
// at x=0/x=W reads as a misprint. The diamond chain is centred on both edges so the
// half-diamonds join into one, and the chevrons complete across the seam.
//
// The band is built in three passes so colour and motion stay independent:
//   pass 1  the dark rules and the diamond chain (ink — the structure)
//   pass 2  short yarn strokes laid *along* the rules (the weft, which animates)
//   pass 3  the medallions (yarn fills)
// Animating only pass 2 means the border drifts like a weft being pulled through a
// loom while the geometry that carries meaning stays put.

import type { CSSProperties } from "react";

const TILE_W = 48;
const TILE_H = 32;

/** Structure: rules + diamond chain + cross + chevrons. Painted in ink. */
const TILE_STRUCT = [
  `M0 3L${TILE_W} 3`,
  `M0 ${TILE_H - 3}L${TILE_W} ${TILE_H - 3}`,
  "M0 16L8.5 6.5L17 16L8.5 25.5Z",
  "M24 6.5L32.5 16L24 25.5L15.5 16Z",
  `M${TILE_W} 16L39.5 6.5L31 16L39.5 25.5Z`,
  "M20.8 16h6.4",
  "M24 12.4v7.2",
  "M10.4 14.4h3.2v3.2h-3.2Z",
  "M34.4 14.4h3.2v3.2h-3.2Z",
  // chevrons, period 24, completing across the tile seam
  "M0 7.5L6 11.5L12 7.5",
  "M12 7.5L18 11.5L24 7.5",
  "M24 7.5L30 11.5L36 7.5",
  "M36 7.5L42 11.5L48 7.5",
  `M0 ${TILE_H - 7.5}L6 ${TILE_H - 11.5}L12 ${TILE_H - 7.5}`,
  `M12 ${TILE_H - 7.5}L18 ${TILE_H - 11.5}L24 ${TILE_H - 7.5}`,
  `M24 ${TILE_H - 7.5}L30 ${TILE_H - 11.5}L36 ${TILE_H - 7.5}`,
  `M36 ${TILE_H - 7.5}L42 ${TILE_H - 11.5}L48 ${TILE_H - 7.5}`,
].join("");

/**
 * Weft: short dashes sitting *on* the two rules, one per tile, spaced so they
 * continue across the seam. This is the layer that animates — shifting along x is
 * what the eye reads as weaving.
 */
const TILE_WEFT = [
  `M2 3h16`,
  `M26 3h14`,
  `M2 ${TILE_H - 3}h14`,
  `M24 ${TILE_H - 3}h16`,
].join("");

type BandProps = {
  /** Rendered height in px. The tile scales by height/32 and repeats horizontally. */
  height?: number;
  className?: string;
  /** Overall opacity. Decoration sits under text contrast. */
  opacity?: number;
  /**
   * Animate the weft. Only ever true in the chrome (header/footer) and only when
   * the reader has not asked for reduced motion — the CSS media query is the
   * authority, this is just the opt-in.
   */
  animated?: boolean;
  /** Draw the yarn medallions. Off for the quiet rules inside content. */
  colour?: boolean;
};

export function TibebBand({
  height = 18,
  className,
  opacity = 0.55,
  animated = false,
  colour = false,
}: BandProps) {
  // A data-URI SVG is its own document and cannot inherit CSS variables, so the
  // tiles are neutral white strokes used as ALPHA MASKS. The ink is painted by
  // background-color, which does inherit — and lets one tile serve every colour.
  const mask = (d: string, strokeWidth = 1.1, filled = false) =>
    `url("data:image/svg+xml,${encodeURIComponent(
      `<svg xmlns="http://www.w3.org/2000/svg" width="${TILE_W}" height="${TILE_H}" viewBox="0 0 ${TILE_W} ${TILE_H}"><path d="${d}" fill="${filled ? "#fff" : "none"}" stroke="#fff" stroke-width="${filled ? 0 : strokeWidth}" stroke-linejoin="round" stroke-linecap="round"/></svg>`,
    )}")`;

  const layer = (
    d: string,
    background: string,
    extra: CSSProperties = {},
    strokeWidth = 1.1,
    filled = false,
  ): CSSProperties => {
    const url = mask(d, strokeWidth, filled);
    return {
      position: "absolute",
      inset: 0,
      backgroundColor: background,
      WebkitMaskImage: url,
      maskImage: url,
      WebkitMaskRepeat: "repeat-x",
      maskRepeat: "repeat-x",
      WebkitMaskPosition: "0 center",
      maskPosition: "0 center",
      WebkitMaskSize: `auto ${height}px`,
      maskSize: `auto ${height}px`,
      ...extra,
    };
  };

  return (
    <div
      className={[className, animated ? "tibeb--animated" : null].filter(Boolean).join(" ")}
      aria-hidden="true"
      style={{ position: "relative", height, opacity }}
    >
      {/* pass 3 (bottom): medallion fills — the yarn, at low weight */}
      {colour && (
        <>
          {/* Solid yarn diamonds, inset by 1px so the ink structure still reads as
              an outline around them — the weave, not a stripe. */}
          <div style={layer("M0 18L8 8L16 18L8 28Z", "var(--tibeb-indigo)", { opacity: 0.85 }, 0, true)} />
          <div style={layer("M24 8L32 18L24 28L16 18Z", "var(--tibeb-red)", { opacity: 0.8 }, 0, true)} />
          <div style={layer(`M${TILE_W} 18L40 8L32 18L40 28Z`, "var(--tibeb-indigo)", { opacity: 0.85 }, 0, true)} />
          <div
            style={layer("M11.6 15.6h1.8v1.8h-1.8ZM34.6 15.6h1.8v1.8h-1.8Z", "var(--tibeb-cream)", { opacity: 1 }, 0, true)}
          />
        </>
      )}

      {/* pass 1: the structure — ink, never moves */}
      <div style={layer(TILE_STRUCT, "currentColor")} />

      {/* pass 2 (top): the weft, which animates */}
      {animated && (
        <div
          className="tibeb-weft"
          style={layer(TILE_WEFT, "var(--tibeb-red)", {}, 1.6)}
        />
      )}
    </div>
  );
}

/** One lozenge with a cross — the motif at lockup scale. */
export function TibebMark({
  size = 26,
  className,
  colour = false,
}: {
  size?: number;
  className?: string;
  colour?: boolean;
}) {
  return (
    <svg
      className={className}
      width={size}
      height={size}
      viewBox="0 0 26 26"
      aria-hidden="true"
      focusable="false"
      style={{ display: "block" }}
    >
      {colour && (
        <>
          <path d="M13 1.2L24.8 13L13 24.8L1.2 13Z" fill="var(--tibeb-indigo)" />
          <path d="M13 6.6L19.4 13L13 19.4L6.6 13Z" fill="var(--tibeb-red)" />
        </>
      )}
      <path
        d="M13 1.2L24.8 13L13 24.8L1.2 13Z M13 6.6L19.4 13L13 19.4L6.6 13Z"
        fill={colour ? "none" : "currentColor"}
        stroke={colour ? "var(--tibeb-cream)" : "none"}
        strokeWidth={colour ? 1.5 : 0}
        fillRule="evenodd"
      />
      <path
        d="M8.6 13h8.8M13 8.6v8.8"
        stroke={colour ? "var(--tibeb-cream)" : "currentColor"}
        strokeWidth="1.6"
        strokeLinecap="round"
      />
    </svg>
  );
}
