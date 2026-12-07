// Page chrome. The wordmark is typographic (no badge-in-a-box); the mark beside it
// is the escarpment reduced to six deliberate strokes, drawn rather than measured
// because at 26px real contour data degenerates into a single line.
//
// Amharic is the source locale (doc 03 R4); English runs are marked lang="en" so
// they pick up Inter's metrics. Strings live here, not inline in pages.

import type { Metadata } from "next";
import type { ReactNode } from "react";
import Link from "next/link";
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
];

/** The escarpment mark: three ridges of decreasing height, one horizon. */
function Mark() {
  return (
    <svg className="brand-mark" viewBox="0 0 26 26" aria-hidden="true" focusable="false">
      <path className="contour" d="M2 18.5c3.1-4.6 5.2-6.9 7.4-6.9 2.5 0 3.3 2.6 5.6 2.6 1.9 0 3.1-1.3 4.6-3.4" />
      <path className="contour" d="M2 22.6c4.2-5.9 7.1-8.8 10.1-8.8 3.4 0 4.6 3.4 7.6 3.4 1.6 0 2.9-.7 4.3-2" />
      <path className="contour" d="M2 14.2c2.2-3.2 3.7-4.8 5.3-4.8 1.8 0 2.4 1.9 4 1.9 1.3 0 2.1-.9 3.2-2.4" opacity=".55" />
      <circle cx="19.6" cy="7.2" r="1.6" fill="currentColor" stroke="none" />
    </svg>
  );
}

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
              <Mark />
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
        </header>
        <main id="main" className="shell-main">
          {children}
        </main>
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
