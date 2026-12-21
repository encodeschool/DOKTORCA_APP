import { useEffect, useRef, useState } from "react";
import { Link } from "react-router-dom";
import { useI18n } from "../i18n";
import { api, JourneyStep, session } from "../services/api";

export default function HomePage() {
  const { t } = useI18n();
  const [journey, setJourney] = useState<JourneyStep[]>([]);
  const [loggedIn, setLoggedIn] = useState(() => session.isLoggedIn());
  const landingRef = useRef<HTMLDivElement>(null);

  useEffect(() => session.subscribe(() => setLoggedIn(session.isLoggedIn())), []);

  useEffect(() => {
    if (!loggedIn) return;
    api.journey().then(setJourney).catch(() => setJourney([]));
  }, [loggedIn]);

  useEffect(() => {
    if (loggedIn || !landingRef.current) return;

    let active = true;
    let cleanUpMotion: (() => void) | undefined;
    void Promise.all([import("gsap"), import("gsap/ScrollTrigger")])
      .then(([gsapModule, scrollTriggerModule]) => {
        if (!active) return;
        const gsap = gsapModule.gsap;
        gsap.registerPlugin(scrollTriggerModule.ScrollTrigger);
        const motion = gsap.matchMedia();
        motion.add("(prefers-reduced-motion: no-preference)", () => {
          const context = gsap.context(() => {
            gsap.fromTo(
              ".landing-hero-photo img",
              { scale: 1.08, yPercent: -2 },
              {
                scale: 1.16,
                yPercent: 4,
                ease: "none",
                scrollTrigger: {
                  trigger: ".landing-hero",
                  start: "top top",
                  end: "bottom top",
                  scrub: true,
                },
              },
            );
            gsap.fromTo(
              ".landing-story-photo img",
              { scale: 1.08 },
              {
                scale: 1,
                ease: "none",
                scrollTrigger: {
                  trigger: ".landing-story",
                  start: "top bottom",
                  end: "bottom top",
                  scrub: true,
                },
              },
            );
          }, landingRef);
          return () => context.revert();
        });
        cleanUpMotion = () => motion.revert();
      })
      .catch((error: unknown) => {
        console.error("Could not load landing page scroll effects.", error);
      });

    return () => {
      active = false;
      cleanUpMotion?.();
    };
  }, [loggedIn]);

  if (!loggedIn) {
    return (
      <div className="landing-page" ref={landingRef}>
        <section className="landing-hero" aria-labelledby="landing-title">
          <div className="landing-hero-copy">
            <p className="landing-kicker">{t("landingKicker")}</p>
            <h1 id="landing-title">{t("landingTitle")}</h1>
            <p className="landing-intro">{t("landingIntro")}</p>
            <div className="landing-actions">
              <Link className="landing-primary" to="/login">{t("landingPrimaryCta")}</Link>
              <Link className="landing-secondary" to="/doctors">{t("landingSecondaryCta")}</Link>
            </div>
          </div>
          <figure className="landing-hero-photo">
            <img
              src="https://images.unsplash.com/photo-1559839734-2b71ea197ec2?auto=format&fit=crop&w=1200&q=85"
              alt={t("landingHeroImageAlt")}
            />
            <figcaption>{t("landingPhotoCaption")}</figcaption>
          </figure>
        </section>

        <section className="landing-care" aria-labelledby="landing-care-title">
          <div className="landing-section-intro">
            <h2 id="landing-care-title">{t("landingCareTitle")}</h2>
            <p>{t("landingCareIntro")}</p>
          </div>
          <div className="landing-features">
            <article className="landing-feature">
              <span className="landing-feature-mark" aria-hidden="true">+</span>
              <h3>{t("landingFindTitle")}</h3>
              <p>{t("landingFindText")}</p>
            </article>
            <article className="landing-feature">
              <span className="landing-feature-mark" aria-hidden="true">+</span>
              <h3>{t("landingVisitsTitle")}</h3>
              <p>{t("landingVisitsText")}</p>
            </article>
            <article className="landing-feature">
              <span className="landing-feature-mark" aria-hidden="true">+</span>
              <h3>{t("landingFamilyTitle")}</h3>
              <p>{t("landingFamilyText")}</p>
            </article>
          </div>
        </section>

        <section className="landing-story" aria-labelledby="landing-story-title">
          <figure className="landing-story-photo">
            <img
              src="https://images.unsplash.com/photo-1576091160399-112ba8d25d1d?auto=format&fit=crop&w=1200&q=85"
              alt={t("landingStoryImageAlt")}
              loading="lazy"
            />
          </figure>
          <div className="landing-story-copy">
            <h2 id="landing-story-title">{t("landingStoryTitle")}</h2>
            <p>{t("landingStoryText")}</p>
            <p>{t("landingStoryFollowup")}</p>
            <Link to="/login">{t("landingPrimaryCta")}</Link>
          </div>
        </section>

        <section className="landing-close" aria-labelledby="landing-close-title">
          <h2 id="landing-close-title">{t("landingCloseTitle")}</h2>
          <p>{t("landingCloseText")}</p>
          <Link className="landing-primary" to="/login">{t("landingCloseCta")}</Link>
        </section>
        <p className="landing-disclaimer">{t("disclaimer")}</p>
      </div>
    );
  }

  return (
    <>
      <section className="hero">
        <div className="hero-copy">
          <h1>{t("heroTitle")}</h1>
          <p>{t("heroText")}</p>
          <Link className="btn hero-action" to="/doctors">{t("findNow")}</Link>
        </div>
        <div className="hero-map" aria-hidden="true">
          <svg className="hero-streets" viewBox="0 0 400 260" preserveAspectRatio="none">
            <path className="street street-major" d="M-12 198 C40 188 52 128 107 123 S190 185 239 122 S305 58 417 48" />
            <path className="street" d="M63 -18 C70 42 110 70 164 82 S239 66 265 16" />
            <path className="street" d="M205 278 C205 218 180 171 207 131 S286 111 345 134 S385 183 417 190" />
            <path className="street" d="M-15 58 C44 76 72 56 119 42 S181 34 219 52" />
          </svg>
          <span className="map-node map-node-one" />
          <span className="map-node map-node-two" />
          <span className="map-node map-node-three" />
          <span className="map-center"><img className="brand-mark-image" src="/salomat-mark.png" alt="" /></span>
        </div>
      </section>
      {journey.length > 0 && (
        <section className="journey-section">
          <h2>{t("journey")}</h2>
          <div className="grid">
            {journey.map((s) => (
              <div className={`card journey-card journey-${s.state.toLowerCase()}`} key={s.title}>
                <strong>{s.state === "DONE" ? "✓ " : s.state === "CURRENT" ? "● " : "○ "}{s.title}</strong>
                <div className="muted">{s.subtitle}</div>
              </div>
            ))}
          </div>
        </section>
      )}
      <p className="muted disclaimer">{t("disclaimer")}</p>
    </>
  );
}
