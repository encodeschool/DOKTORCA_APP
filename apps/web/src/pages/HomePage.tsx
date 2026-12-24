import { useEffect, useRef, useState } from "react";
import { Link } from "react-router-dom";
import DashboardOverview from "../components/DashboardOverview";
import WellnessProgress from "../components/WellnessProgress";
import UzbekistanMap from "../components/UzbekistanMap";
import { useI18n } from "../i18n";
import { api, Appointment, JourneyStep, session } from "../services/api";

interface DashboardData {
  appointments: Appointment[];
  familyCount: number;
  prescriptionsCount: number;
  timelineCount: number;
  selfMemberId: string | null;
}

function journeyTitle(title: string, t: ReturnType<typeof useI18n>["t"]) {
  switch (title) {
    case "Consultation": return t("journeyConsultation");
    case "Treatment": return t("journeyTreatment");
    case "Follow-up appointment": return t("journeyFollowup");
    case "Preventive checkup": return t("journeyPreventive");
    default: return title;
  }
}

function journeyStateLabel(state: JourneyStep["state"], t: ReturnType<typeof useI18n>["t"]) {
  switch (state) {
    case "DONE": return t("journeyCompleted");
    case "CURRENT": return t("journeyCurrent");
    default: return t("journeyUpcoming");
  }
}

export default function HomePage() {
  const { t } = useI18n();
  const [journey, setJourney] = useState<JourneyStep[]>([]);
  const [dashboard, setDashboard] = useState<DashboardData | null>(null);
  const [loggedIn, setLoggedIn] = useState(() => session.isLoggedIn());
  const landingRef = useRef<HTMLDivElement>(null);

  useEffect(() => session.subscribe(() => setLoggedIn(session.isLoggedIn())), []);

  useEffect(() => {
    if (!loggedIn) return;
    Promise.all([
      api.journey(),
      api.myAppointments(),
      api.prescriptions(),
      api.family(),
      api.timeline(0),
    ]).then(([journeyData, appointments, prescriptions, family, timeline]) => {
      setJourney(journeyData);
      setDashboard({
        appointments,
        familyCount: family.length,
        prescriptionsCount: prescriptions.length,
        timelineCount: timeline.length,
        selfMemberId: family.find((member) => member.relation === "SELF")?.id ?? null,
      });
    }).catch(() => {
      setJourney([]);
      setDashboard(null);
    });
  }, [loggedIn]);

  useEffect(() => {
    if (loggedIn || !landingRef.current) return;

    let active = true;
    let cleanUpMotion: (() => void) | undefined;
    const tiltCleanups: Array<() => void> = [];
    void Promise.all([import("gsap"), import("gsap/ScrollTrigger")])
      .then(([gsapModule, scrollTriggerModule]) => {
        if (!active) return;
        const gsap = gsapModule.gsap;
        gsap.registerPlugin(scrollTriggerModule.ScrollTrigger);
        const motion = gsap.matchMedia();
        motion.add("(prefers-reduced-motion: no-preference)", () => {
          const context = gsap.context(() => {
            gsap.fromTo(
              ".landing-hero-copy > *",
              { opacity: 0, y: 28 },
              {
                opacity: 1,
                y: 0,
                duration: 0.75,
                stagger: 0.08,
                ease: "power3.out",
                clearProps: "opacity,transform",
              },
            );
            gsap.fromTo(
              ".landing-hero-photo",
              { opacity: 0, rotateY: -7, y: 24 },
              {
                opacity: 1,
                rotateY: 0,
                y: 0,
                duration: 1,
                delay: 0.18,
                ease: "power3.out",
                clearProps: "opacity,transform",
              },
            );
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
              ".landing-care .landing-section-intro",
              { opacity: 0, y: 34 },
              {
                opacity: 1,
                y: 0,
                duration: 0.8,
                ease: "power3.out",
                scrollTrigger: {
                  trigger: ".landing-care",
                  start: "top 78%",
                  once: true,
                },
              },
            );
            gsap.fromTo(
              ".landing-feature",
              { opacity: 0, y: 28, rotateX: -6 },
              {
                opacity: 1,
                y: 0,
                rotateX: 0,
                duration: 0.65,
                stagger: 0.12,
                ease: "power3.out",
                scrollTrigger: {
                  trigger: ".landing-features",
                  start: "top 78%",
                  once: true,
                },
              },
            );
            gsap.fromTo(
              ".landing-story-photo",
              { opacity: 0, rotateY: 8, x: -24 },
              {
                opacity: 1,
                rotateY: 0,
                x: 0,
                duration: 0.9,
                ease: "power3.out",
                scrollTrigger: {
                  trigger: ".landing-story",
                  start: "top 72%",
                  once: true,
                },
              },
            );
            gsap.fromTo(
              ".landing-story-copy",
              { opacity: 0, y: 30 },
              {
                opacity: 1,
                y: 0,
                duration: 0.8,
                delay: 0.12,
                ease: "power3.out",
                scrollTrigger: {
                  trigger: ".landing-story",
                  start: "top 72%",
                  once: true,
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
            gsap.fromTo(
              ".landing-close",
              { opacity: 0, scale: 0.96, y: 36 },
              {
                opacity: 1,
                scale: 1,
                y: 0,
                duration: 0.85,
                ease: "power3.out",
                scrollTrigger: {
                  trigger: ".landing-close",
                  start: "top 82%",
                  once: true,
                },
              },
            );

            landingRef.current?.querySelectorAll<HTMLElement>("[data-tilt]").forEach((element) => {
              const rotateX = gsap.quickTo(element, "rotateX", { duration: 0.35, ease: "power2.out" });
              const rotateY = gsap.quickTo(element, "rotateY", { duration: 0.35, ease: "power2.out" });
              const moveX = gsap.quickTo(element, "x", { duration: 0.35, ease: "power2.out" });
              const moveY = gsap.quickTo(element, "y", { duration: 0.35, ease: "power2.out" });

              const handleMove = (event: PointerEvent) => {
                const bounds = element.getBoundingClientRect();
                const x = (event.clientX - bounds.left) / bounds.width - 0.5;
                const y = (event.clientY - bounds.top) / bounds.height - 0.5;
                rotateX(-y * 7);
                rotateY(x * 9);
                moveX(x * 5);
                moveY(y * 5);
              };
              const handleLeave = () => {
                rotateX(0);
                rotateY(0);
                moveX(0);
                moveY(0);
              };

              element.addEventListener("pointermove", handleMove);
              element.addEventListener("pointerleave", handleLeave);
              tiltCleanups.push(() => {
                element.removeEventListener("pointermove", handleMove);
                element.removeEventListener("pointerleave", handleLeave);
              });
            });
          }, landingRef);
          return () => context.revert();
        });
        cleanUpMotion = () => {
          tiltCleanups.forEach((cleanup) => cleanup());
          motion.revert();
        };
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
          <figure className="landing-hero-photo" data-tilt>
            <img
              src="https://images.unsplash.com/photo-1559839734-2b71ea197ec2?auto=format&fit=crop&w=1200&q=85"
              alt={t("landingHeroImageAlt")}
            />
            <div className="landing-hero-chip landing-hero-chip-family" aria-hidden="true">
              <span className="landing-chip-dot" />
              {t("family")}
            </div>
            <div className="landing-hero-chip landing-hero-chip-appointments" aria-hidden="true">
              <span className="landing-chip-dot" />
              {t("appointments")}
            </div>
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
          <figure className="landing-story-photo" data-tilt>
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
      {dashboard && (
        <WellnessProgress memberId={dashboard.selfMemberId} />
      )}
      {dashboard && (
        <DashboardOverview
          familyCount={dashboard.familyCount}
          appointments={dashboard.appointments}
          prescriptionsCount={dashboard.prescriptionsCount}
          timelineCount={dashboard.timelineCount}
          journey={journey}
        />
      )}
      <UzbekistanMap />
      {journey.length > 0 && (
        <section className="journey-section" aria-labelledby="journey-title">
          <div className="journey-heading">
            <div>
              <h2 id="journey-title">{t("journey")}</h2>
              <p>{t("journeyIntro")}</p>
            </div>
          </div>
          <ol className="journey-timeline">
            {journey.map((step, index) => {
              const state = step.state.toLowerCase();
              const marker = step.state === "DONE" ? "✓" : step.state === "CURRENT" ? "●" : "○";
              return (
                <li className={`journey-step journey-${state}`} key={step.title}>
                  <span className="journey-marker" aria-hidden="true">{marker}</span>
                  <article className="journey-step-card">
                    <div className="journey-step-meta">
                      <span>{String(index + 1).padStart(2, "0")}</span>
                      <span>{journeyStateLabel(step.state, t)}</span>
                    </div>
                    <h3>{journeyTitle(step.title, t)}</h3>
                    <p>{step.subtitle}</p>
                  </article>
                </li>
              );
            })}
          </ol>
        </section>
      )}
      <p className="muted disclaimer">{t("disclaimer")}</p>
    </>
  );
}
