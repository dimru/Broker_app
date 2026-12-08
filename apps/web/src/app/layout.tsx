// Page chrome. The wordmark is typographic (no badge-in-a-box); the mark beside it
// is the escarpment reduced to six deliberate strokes, drawn rather than measured
// because at 26px real contour data degenerates into a single line.
//
// Amharic is the source locale (doc 03 R4); English runs are marked lang="en" so
// they pick up Inter's metrics. Strings live here, not inline in pages.
//
// The mark is a tibeb lozenge — the woven border on Ethiopian cloth — because the
// region's identity is cloth and smoke, not terrain. The escarpment used to be
// here; it read as a squiggle at 28px, and it was the wrong idea anyway.
//
// The coloured bands under the header and above the footer are the same weave at
// full strength, with the weft drifting. They are pure decoration: the yarn palette
// is closed to four values and the token gate refuses any of it outside a tibeb
// rule, so a red stripe can never end up meaning "warning".

import type { Metadata } from "next";
import type { ReactNode } from "react";
import Link from "next/link";
import { TibebBand, TibebMark } from "@/components/Tibeb";
import "./globals.css";

export const metadata: Metadata = {
  title: {
    default: "WolloNet — የተረጋገጠ ገበያ",
    template: "%s · WolloNet",
  },
  description:
    "Rentals, homes, vehicles and goods from verified sellers in Dessie. Every green seal opens its evidence: who checked it, when, and the reference number.",
};

const NAV = [
  { href: "/browse?vertical=rental", am: "ኪራይ", en: "Rentals" },
  { href: "/browse?vertical=sale", am: "ሽያጭ", en: "For sale" },
  { href: "/browse?vertical=vehicle", am: "ተሽከርካሪ", en: "Vehicles" },
  { href: "/browse?vertical=goods", am: "ዕቃዎች", en: "Goods" },
  // The sell entry point. Placed last because browsing is what most visitors do;
  // posting is the action a minority takes, and it should not compete with browse.
  { href: "/sell", am: "ማስታወቂያ ያስገቡ", en: "Post" },
  { href: "/my", am: "የእኔ", en: "Mine" },
];

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="am">
      <body>
        <a className="skip" href="#main">
          ወደ ዋናው ይሂዱ
        </a>
        <header className="shell-header">
          <div className="shell-inner">
            <Link href="/" className="brand" aria-label="WolloNet — የተረጋገጠ ገበያ">
              <TibebMark className="brand-mark" colour />
              <span className="brand-rest">
                Wollo<span className="brand-light">Net</span>
              </span>
            </Link>
            <nav aria-label="Primary">
              <ul className="nav">
                {NAV.map((n) => (
                  <li key={n.href}>
                    <Link href={n.href}>{n.am}</Link>
                  </li>
                ))}
              </ul>
            </nav>
          </div>
          {/* The chrome band: the weave at full colour, weft drifting. Decoration,
              and the token gate keeps it away from anything that means something. */}
          <div className="tibeb-chrome tibeb-chrome-top" aria-hidden="true">
            <TibebBand height={22} opacity={0.95} animated colour />
          </div>
        </header>
        <main id="main" className="shell-main">
          {children}
        </main>
        <div className="tibeb-chrome tibeb-chrome-foot" aria-hidden="true">
          <TibebBand height={22} opacity={0.95} animated colour />
        </div>
        <footer className="shell-footer">
          <div className="shell-inner">
            <p className="latin" lang="en">
              WolloNet · Dessie, Amhara · Every green seal opens its evidence.
            </p>
            <p className="small">
              ሁሉም አረንጓዴ ማህተም የራሱን ማስረጃ ይከፍታል።
            </p>
          </div>
        </footer>
      </body>
    </html>
  );
}
