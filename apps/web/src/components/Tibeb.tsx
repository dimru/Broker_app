// Tibeb — the woven border on Ethiopian cloth — as geometry.
//
// Two components live here because the motif works at two scales:
//
//   <TibebBand>  a repeating frieze, tiled with <pattern>. Used as a structural
//                rule: above the hero, under section heads, along card edges.
//   <TibebMark>  one lozenge with a cross, the same figure reduced to a single
//                lockup. Used where there is no room to repeat anything.
//
// Continuity across the tile edge is the whole game: a motif that does not line
// up at x=0/x=W reads as a misprint, not a pattern. The diamond chain is centred
// at x = 0 and x = W so the two half-diamonds join into one.
//
// Colour: currentColor, so the caller decides. It is never green — verified green
// belongs to the seal (doc 03 §3), and a decorative border is exactly the kind of
// "accent" that rule exists to prevent.

const TILE_W = 48;
const TILE_H = 32;

/** One tile of the diamond-and-chevron frieze. Generated, not hand-traced. */
const TILE_PATH = [
  // the two rule lines
  `M0 3L${TILE_W} 3`,
  `M0 ${TILE_H - 3}L${TILE_W} ${TILE_H - 3}`,
  // diamond chain, centred on the tile edges so neighbours join cleanly
  "M0 16L8.5 6.5L17 16L8.5 25.5Z",
  "M24 6.5L32.5 16L24 25.5L15.5 16Z",
  "M48 16L39.5 6.5L31 16L39.5 25.5Z",
  // cross in the interior diamond only
  "M20.8 16h6.4",
  "M24 12.4v7.2",
  // studs between diamonds
  "M10.4 14.4h3.2v3.2h-3.2Z",
  "M34.4 14.4h3.2v3.2h-3.2Z",
  // chevrons hugging each rule (period 24, meeting at the tile edges)
  "M0 7.5L6 11.5L12 7.5",
  "M12 7.5L18 11.5L24 7.5",
  "M24 7.5L30 11.5L36 7.5",
  "M36 7.5L42 11.5L48 7.5",
  `M0 ${TILE_H - 7.5}L6 ${TILE_H - 11.5}L12 ${TILE_H - 7.5}`,
  `M12 ${TILE_H - 7.5}L18 ${TILE_H - 11.5}L24 ${TILE_H - 7.5}`,
  `M24 ${TILE_H - 7.5}L30 ${TILE_H - 11.5}L36 ${TILE_H - 7.5}`,
  `M36 ${TILE_H - 7.5}L42 ${TILE_H - 11.5}L48 ${TILE_H - 7.5}`,
].join("");

type BandProps = {
  /** Rendered height in px. The tile scales by height/32 and repeats horizontally. */
  height?: number;
  className?: string;
  /** Opacity of the ink. Decoration should sit well under text contrast. */
  opacity?: number;
};

/**
 * A repeating tibeb frieze.
 *
 * Implemented with CSS background-repeat rather than a stretched <svg>: a 48×32
 * tile drawn into a 1200×16 box turns every diamond into a sliver, which is the
 * opposite of what a woven border looks like. The tile is inlined as a data URI
 * and repeated at its natural aspect, so the weave keeps its proportions at any
 * page width and costs no extra request.
 */
export function TibebBand({ height = 18, className, opacity = 0.55 }: BandProps) {
  // The stroke is white, not currentColor: a data-URI SVG is its own document and
  // cannot inherit a CSS variable, so `currentColor` there resolves to black and
  // the caller's colour is silently ignored. Instead the tile is used as an ALPHA
  // MASK and the ink is painted by background-color, which does inherit.
  const tile = `<svg xmlns="http://www.w3.org/2000/svg" width="${TILE_W}" height="${TILE_H}" viewBox="0 0 ${TILE_W} ${TILE_H}"><path d="${TILE_PATH}" fill="none" stroke="#fff" stroke-width="1.1" stroke-linejoin="round"/></svg>`;
  const url = `url("data:image/svg+xml,${encodeURIComponent(tile)}")`;

  const maskStyle = {
    WebkitMaskImage: url,
    maskImage: url,
    WebkitMaskRepeat: "repeat-x",
    maskRepeat: "repeat-x",
    WebkitMaskPosition: "center",
    maskPosition: "center",
    WebkitMaskSize: `auto ${height}px`,
    maskSize: `auto ${height}px`,
  } as React.CSSProperties;

  return (
    <div
      className={className}
      aria-hidden="true"
      style={{
        height,
        opacity,
        backgroundColor: "currentColor",
        ...maskStyle,
      }}
    />
  );
}

/** One lozenge with a cross — the motif at lockup scale. */
export function TibebMark({ size = 26, className }: { size?: number; className?: string }) {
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
      {/* Filled lozenge with a knocked-out inner lozenge (evenodd), then a cross
          inside the hole: the woven medallion, not a gemstone outline. */}
      <path
        d="M13 1.2L24.8 13L13 24.8L1.2 13Z M13 6.6L19.4 13L13 19.4L6.6 13Z"
        fill="currentColor"
        fillRule="evenodd"
      />
      <path d="M8.6 13h8.8M13 8.6v8.8" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" />
    </svg>
  );
}
