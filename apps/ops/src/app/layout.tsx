import type { Metadata } from "next";
import type { ReactNode } from "react";
import Link from "next/link";
import "./globals.css";

export const metadata: Metadata = {
  title: "WolloNet ops",
  robots: { index: false, follow: false },
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en">
      <body>
        <header className="bar">
          <div className="bar-inner">
            <Link href="/" className="brand">
              <span className="mark" aria-hidden="true">
                W
              </span>
              <span>WolloNet ops</span>
            </Link>
            <nav aria-label="Ops">
              <ul className="nav">
                <li>
                  <Link href="/">Queue</Link>
                </li>
                <li>
                  <Link href="/issue">Issue verification</Link>
                </li>
              </ul>
            </nav>
            <span className="stamp">not public · staging data</span>
          </div>
        </header>
        <main>{children}</main>
      </body>
    </html>
  );
}
