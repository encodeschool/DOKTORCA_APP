import { useEffect, useState } from "react";
import { useI18n } from "../i18n";
import { api, WellnessSummary } from "../services/api";

export default function DashboardPage() {
  const { t } = useI18n();
  const [stats, setStats] = useState<Record<string, number>>({});
  const [error, setError] = useState<string | null>(null);
  const [wellness, setWellness] = useState<WellnessSummary | null>(null);
  const [wellnessError, setWellnessError] = useState<string | null>(null);
  useEffect(() => { api.stats().then(setStats).catch((e) => setError(e.message)); }, []);
  useEffect(() => {
    api.wellnessSummary().then(setWellness).catch((e) => setWellnessError(e.message));
  }, []);
  const entries = Object.entries(stats);
  const featured = entries.find(([key]) => key.toLowerCase() === "users") ?? entries[0];
  const breakdown = featured ? entries.filter(([key]) => key !== featured[0]) : [];

  return (
    <>
      <h1>{t("stats")}</h1>
      {error && <p className="error">{error}</p>}
      <section className="wellness-admin" aria-labelledby="wellness-admin-title">
        <div className="wellness-admin-heading">
          <div>
            <h2 id="wellness-admin-title">{t("wellnessOverview")}</h2>
            <p>{t("wellnessPrivacy")}</p>
          </div>
        </div>
        {wellnessError && <p className="error" role="alert">{wellnessError}</p>}
        {!wellness && !wellnessError ? (
          <p className="wellness-admin-loading">{t("loading")}</p>
        ) : wellness && (
          <div className="wellness-admin-metrics">
            <article>
              <span>{t("recentlyActiveProfiles")}</span>
              <strong>{wellness.recentlyActiveProfiles.toLocaleString()}</strong>
            </article>
            <article>
              <span>{t("averageBmi")}</span>
              <strong>{wellness.averageLatestBmi == null ? "—" : wellness.averageLatestBmi.toFixed(1)}</strong>
            </article>
            <article>
              <span>{t("averageStepsToday")}</span>
              <strong>{wellness.averageStepsToday == null ? "—" : Math.round(wellness.averageStepsToday).toLocaleString()}</strong>
            </article>
            <article>
              <span>{t("averageWaterToday")}</span>
              <strong>{wellness.averageWaterMlToday == null ? "—" : `${Math.round(wellness.averageWaterMlToday).toLocaleString()} ml`}</strong>
            </article>
          </div>
        )}
      </section>
      {featured && (
        <div className="overview-grid">
          <section className="featured-metric">
            <span>{featured[0]}</span>
            <strong>{featured[1].toLocaleString()}</strong>
          </section>
          <section className="metric-breakdown" aria-label={t("stats")}>
            {breakdown.map(([key, value]) => (
              <div className="metric-row" key={key}>
                <span>{key}</span>
                <strong>{value.toLocaleString()}</strong>
              </div>
            ))}
          </section>
        </div>
      )}
    </>
  );
}
