import type { Metadata } from "next";
import { SellForm } from "@/components/SellForm";
import { currentUser } from "@/lib/session";

export const metadata: Metadata = {
  title: "ማስታወቂያ ማስገባት",
  description: "Post a rental, property, vehicle or goods listing on WolloNet.",
};

// The shell reads the session so the form can say honestly whether saving is
// possible, rather than offering a button that fails. That makes the route dynamic,
// which is correct: whether you can save is a per-request fact.
export default async function SellPage() {
  const user = await currentUser();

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

      <SellForm signedIn={Boolean(user)} />
    </>
  );
}
