// Page chrome. Deliberately plain: doc 03 reserves the entire colour budget for
// the badge, so the shell is ink/surface only. Amharic is the default locale
// (doc 03 §9) with English available; strings live here, not inline in pages.

import type { Metadata } from "next";
import type { ReactNode } from "react";
import Link from "next/link";
import "./globals.css";

export const metadata: Metadata = {
  title: "WolloNet — የተረጋገጠ ገበያ",
  description:
    "Rentals, homes, vehicles and goods from verified sellers in Dessie. Every green seal links to its evidence.",
};

const NAV = [
  { href: "/", am: "ገጽ መጀመሪያ", en: "Home" },
  { href: "/browse?vertical=rental", am: "ኪራይ", en: "Rentals" },
  { href: "/browse?vertical=sale", am: "ሽያጭ", en: "For sale" },
  { href: "/browse?vertical=vehicle", am: "ተሽከርካሪ", en: "Vehicles" },
  { href: "/browse?vertical=goods", am: "ዕቃዎች", en: "Goods" },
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
            <Link href="/" className="brand" aria-label="WolloNet home">
              <span className="brand-mark" aria-hidden="true">
                W
              </span>
              <span className="brand-name">WolloNet</span>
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
            <p>
              WolloNet · Dessie · <span lang="en">Every green seal opens its evidence.</span>
            </p>
            <p className="muted">ሁሉም አረንጓዴ ማህተም የራሱን ማስረጃ ይከፍታል።</p>
          </div>
        </footer>
      </body>
    </html>
  );
}
