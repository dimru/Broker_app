import type { Metadata } from "next";
import { SellForm } from "@/components/SellForm";

export const metadata: Metadata = {
  title: "ማስታወቂያ ማስገባት",
  description: "Post a rental, property, vehicle or goods listing on WolloNet.",
};

// A static shell around a client form. Deliberately no data fetching: this page
// must render for a visitor with no session, which is every visitor today.
export default function SellPage() {
  return (
    <>
      <header className="page-head">
        <span className="hero-eyebrow latin" lang="en">
          Post a listing
        </span>
        <h1>ማስታወቂያ ያስገቡ</h1>
        <p className="muted">
          ከመታየቱ በፊት ምን እንደሚፈልግ በቅድሚያ እንነግርዎታለን። ከዚያ ምንም አያስደንቅም።
        </p>
        <p className="muted small latin" lang="en">
          We tell you what a listing needs before you write it — not after.
        </p>
      </header>

      <SellForm />
    </>
  );
}
