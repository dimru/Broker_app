import type { Metadata } from "next";
import type { ReactNode } from "react";
import Link from "next/link";
import "./globals.css";

export const metadata: Metadata = {
  title: "WolloNet ops",
  robots: { index: false, follow: false },
};

/** The same escarpment mark as the public site, in amber on ink. */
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
    <html lang="en">
      <body>
        <header className="bar">
          <div className="bar-inner">
            <Link href="/" className="brand" aria-label="WolloNet ops">
              <Mark />
              <span>WolloNet</span>
              <span className="brand-tag">ops</span>
            </Link>
            <nav aria-label="Ops">
              <div className="nav">
                <Link href="/">Queue</Link>
                <Link href="/issue">Issue verification</Link>
              </div>
            </nav>
            <div className="bar-end">
              <span className="bar-note">not public · staging data</span>
            </div>
          </div>
        </header>
        <main className="shell">{children}</main>
        <footer className="foot">
          A green seal exists only because a named staff member issued it. This console is
          not deployed — see <code>docs/gate-4-ops-console.md</code>.
        </footer>
      </body>
    </html>
  );
}
