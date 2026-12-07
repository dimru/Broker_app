// GENERATED from packages/tokens/tokens.json — do not hand-edit.
// Regenerate: node scripts/generate-tokens.mjs

const tokens = {
  "$comment": "Transcribed from 03-design-rules-and-system.md §3 (colour table), §5 (typography), §13 (token JSON). This is the APPROVED BASELINE. When Figma has published styles, the sync job diffs them against this file and opens design-token-drift on any mismatch — designers never silently repaint the trust badge (§5.2).",
  "meta": {
    "source": "03-design-rules-and-system.md §3/§5/§13",
    "version": "1.0.0-baseline",
    "figma_sync": "PENDING — Figma file 9qgk6xLcQWvG6DcKWMipFX is empty (one blank page, 0 styles)"
  },
  "colors": {
    "brand": {
      "primary": "#0B4F6C",
      "primaryDark": "#083A4F"
    },
    "accent": {
      "amber": "#E8A33D"
    },
    "verified": {
      "green": "#0E7C57"
    },
    "warning": {
      "amber": {
        "text": "#B54708"
      }
    },
    "danger": {
      "red": "#B42318"
    },
    "unverified": {
      "grey": "#6B7280"
    },
    "ink": {
      "400": "#9CA3AF",
      "600": "#4B5563",
      "900": "#101418"
    },
    "surface": {
      "0": "#FFFFFF",
      "50": "#F5F7F6"
    },
    "border": {
      "200": "#E5E7EB"
    },
    "tibeb": {
      "red": "#8C3B2A",
      "indigo": "#24406B",
      "cream": "#F3EADB"
    }
  },
  "semantic_rules": {
    "verified.green": "RESERVED for the Verified badge only. Never a success toast, button, chart or accent. Enforced by scripts/check-token-semantics.mjs in CI.",
    "unverified": "Grey outline, circle glyph, never filled, never green, never a checkmark.",
    "contrast": {
      "brand.primary": "8.6:1",
      "verified.green": "5.4:1",
      "warning.amber.text": "5.1:1",
      "danger.red": "6.6:1",
      "unverified.grey": "4.8:1",
      "ink.900": "16.9:1",
      "ink.600": "7.6:1",
      "ink.400": "2.8:1 — never body text"
    },
    "tibeb": "Decorative textile colour for the woven border only. NEVER used for state, money, price, or trust. It may not appear on the seal, on a button, or in any component that also encodes verification — a colourful stripe next to a green check would dilute the one colour that must mean exactly one thing. Enforced by scripts/check-web-tokens.mjs: tibeb hexes may appear only in selectors whose name contains 'tibeb'."
  },
  "space": [
    0,
    4,
    8,
    12,
    16,
    24,
    32,
    48
  ],
  "radius": {
    "chip": 4,
    "card": 8,
    "sheet": 16,
    "pill": 999
  },
  "type": {
    "display": {
      "size": 28,
      "weight": 600,
      "lh": 1.2
    },
    "h1": {
      "size": 24,
      "weight": 600,
      "lh": 1.25
    },
    "h2": {
      "size": 20,
      "weight": 600,
      "lh": 1.3
    },
    "price": {
      "size": 20,
      "weight": 600,
      "lh": 1.2,
      "numeric": "tabular"
    },
    "body": {
      "size": 16,
      "weight": 400,
      "lh": 1.55
    },
    "bodyS": {
      "size": 14,
      "weight": 400,
      "lh": 1.5
    },
    "badge": {
      "size": 12,
      "weight": 600,
      "lh": 1.2,
      "tracking": "0.04em"
    }
  },
  "fonts": {
    "latin": [
      "Inter",
      "Inter Tight"
    ],
    "ethiopic": [
      "Noto Sans Ethiopic"
    ],
    "status": "font files not bundled yet — licensing + subsetting decided in Gate 1"
  },
  "ethiopicOverrides": {
    "sizeDelta": 1,
    "lineHeightDelta": 0.08
  },
  "touch": {
    "minTarget": 48,
    "minGap": 8
  },
  "motion": {
    "micro": 150,
    "transition": 250,
    "sheet": 400,
    "easing": "cubic-bezier(0.2,0,0,1)"
  },
  "budget": {
    "criticalCss": "14KB",
    "bundle": "100KB",
    "thumb": "20KB",
    "photo": "120KB",
    "apiPayload": "50KB"
  }
} as const;

export default {
  theme: {
    extend: {
      colors: {
        brand: { DEFAULT: tokens.colors.brand.primary, dark: tokens.colors.brand.primaryDark },
        accent: { amber: tokens.colors.accent.amber },
        verified: { green: tokens.colors.verified.green },
        warning: { text: tokens.colors.warning.amber.text },
        danger: { red: tokens.colors.danger.red },
        unverified: { grey: tokens.colors.unverified.grey },
        ink: tokens.colors.ink,
        surface: tokens.colors.surface,
        border: tokens.colors.border,
      },
      spacing: Object.fromEntries(tokens.space.map((v: number) => [String(v), `${v}px`])),
      borderRadius: tokens.radius,
      fontSize: Object.fromEntries(
        Object.entries(tokens.type).map(([k, v]: [string, any]) => [k, [`${v.size}px`, { lineHeight: String(v.lh), fontWeight: String(v.weight) }]])
      ),
      transitionDuration: tokens.motion as any,
    },
  },
  plugins: [],
};
