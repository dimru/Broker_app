"use client";

// Tella smoke that reacts to scrolling — stir it, and it works while you move,
// then settles back to simply smoking.
//
// The model is physical rather than decorative:
//   · scroll velocity is absorbed into `energy` (additive, capped)
//   · energy DECAYS every frame, so motion is borrowed, never permanent
//   · energy drives two things only — drift speed and brightness. The puffs never
//     change position discontinuously, because a smoke cloud that jumps is a bug,
//     not an effect.
//
// Cost discipline: one requestAnimationFrame loop that writes a CSS custom
// property on a single element. No React state per frame, so nothing re-renders.
// The loop STOPS as soon as energy reaches zero — a settled page costs nothing.
//
// Falling back honestly: with JavaScript off, prefers-reduced-motion set, or on a
// touch device, the plate renders static smoke. It is decoration; nothing in the
// product depends on it.

import { useEffect, useRef } from "react";
import { Smoke } from "./Smoke";

export function SmokePlate() {
  const ref = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    const el = ref.current;
    if (!el) return;

    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)");
    if (reduce.matches) return;
    // Touch: the plate is usually off-screen while you scroll a listing grid, and
    // a per-frame filter on a phone is exactly the kind of cost this product does
    // not spend on decoration. Static smoke on touch, by design.
    if (window.matchMedia("(hover: none)").matches) return;

    let energy = 0; // 0 = calm, 1.6 = fully stirred
    let lastY = window.scrollY;
    let lastT: number | null = null; // set on the first scroll, never at mount
    let frame = 0;
    let still = 0; // consecutive frames with no meaningful movement

    const onScroll = () => {
      const now = performance.now();
      // Measure against the previous scroll event, not against mount time — a
      // first event three seconds after load would otherwise look like a crawl.
      const dt = lastT === null ? 16 : Math.min(Math.max(now - lastT, 8), 120);
      const dy = Math.abs(window.scrollY - lastY);
      lastY = window.scrollY;
      lastT = now;

      // px per ms. A mouse wheel delivers ~10 px/frame (≈0.6 px/ms); a thumb
      // flick is 1–3 px/ms. Normalise so a deliberate scroll reaches full power
      // and a flick pegs it, without a phone tapping the cap on a stray nudge.
      const v = Math.min(dy / dt / 0.8, 1);
      energy = Math.min(energy + v * 1.15, 1.6);
      still = 0;

      if (!frame) frame = requestAnimationFrame(tick);
    };

    let prev = performance.now();
    const tick = (now: number) => {
      const dt = Math.min((now - prev) / 1000, 0.05);
      prev = now;

      // Exponential settle: full power is spent in ~1.6 s, then it simply
      // smokes again. Never a hard cut, never sticky.
      energy *= Math.exp(-dt * 1.9);
      if (energy < 0.004) {
        energy = 0;
        el.classList.remove("is-stirred");
      }

      el.style.setProperty("--stir", energy.toFixed(3));
      // Class, not React state: one DOM write, no re-render. Only while stirred
      // does the smoke carry a filter; at rest there is nothing to composite.
      const hot = energy > 0.01;
      if (hot !== el.classList.contains("is-stirred")) {
        el.classList.toggle("is-stirred", hot);
        // The chrome weaves with the same input. One class on <html> rather than
        // on the bands, so header, footer and plate can never disagree.
        document.documentElement.classList.toggle("is-stirred", hot);
      }

      if (energy > 0) {
        frame = requestAnimationFrame(tick);
      } else {
        frame = 0;
      }
    };

    // Passive: this must never delay a scroll.
    window.addEventListener("scroll", onScroll, { passive: true });

    // Pause the drift when the plate leaves the viewport. Decoration must not
    // spend frames on a phone while the reader is reading a listing.
    const io = new IntersectionObserver(
      ([entry]) => el.classList.toggle("is-offscreen", !entry.isIntersecting),
      { rootMargin: "120px" },
    );
    io.observe(el);

    return () => {
      window.removeEventListener("scroll", onScroll);
      io.disconnect();
      if (frame) cancelAnimationFrame(frame);
    };
  }, []);

  return (
    <div ref={ref} className="smoke-plate" aria-hidden="true">
      <Smoke className="smoke" />
      <span className="hero-plate-label latin" lang="en">
        Tella smoke · Wollo
      </span>
    </div>
  );
}
