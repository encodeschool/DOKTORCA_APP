import { useEffect, useState } from "react";
import { useI18n } from "../i18n";
import { api } from "../services/api";

export default function DashboardPage() {
  const { t } = useI18n();
  const [stats, setStats] = useState<Record<string, number>>({});
  const [error, setError] = useState<string | null>(null);
  useEffect(() => { api.stats().then(setStats).catch((e) => setError(e.message)); }, []);
  const entries = Object.entries(stats);
  const featured = entries.find(([key]) => key.toLowerCase() === "users") ?? entries[0];
  const breakdown = featured ? entries.filter(([key]) => key !== featured[0]) : [];

  return (
    <>
      <h1>{t("stats")}</h1>
      {error && <p className="error">{error}</p>}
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
