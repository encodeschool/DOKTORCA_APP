import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { useI18n } from "../i18n";
import { api, JourneyStep, session } from "../services/api";

export default function HomePage() {
  const { t } = useI18n();
  const [journey, setJourney] = useState<JourneyStep[]>([]);

  useEffect(() => {
    if (session.isLoggedIn()) api.journey().then(setJourney).catch(() => setJourney([]));
  }, []);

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
