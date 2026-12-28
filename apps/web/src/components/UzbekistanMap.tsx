import { useCallback, useEffect, useState } from "react";
import {
  FiActivity,
  FiBriefcase,
  FiHome,
  FiPlusSquare,
  FiUser,
  FiUsers,
} from "react-icons/fi";
import uzbekistanSvg from "../../../shared/uzbekistan.svg?raw";
import { useI18n } from "../i18n";
import { api, MapSummary } from "../services/api";

export default function UzbekistanMap() {
  const { lang, t } = useI18n();
  const [summary, setSummary] = useState<MapSummary | null>(null);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState(false);

  const loadSummary = useCallback(async () => {
    setLoading(true);
    setLoadError(false);
    setSummary(null);
    try {
      setSummary(await api.mapSummary());
    } catch {
      setLoadError(true);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadSummary();
  }, [loadSummary]);

  const metrics = [
    { key: "pharmacies", label: t("regionalPharmacies"), Icon: FiBriefcase },
    { key: "laboratories", label: t("regionalLaboratories"), Icon: FiActivity },
    { key: "clinics", label: t("regionalClinics"), Icon: FiHome },
    { key: "hospitals", label: t("regionalHospitals"), Icon: FiPlusSquare },
    { key: "doctors", label: t("regionalDoctors"), Icon: FiUser },
    { key: "users", label: t("regionalAppUsers"), Icon: FiUsers },
  ] as const;
  const numberFormat = new Intl.NumberFormat(lang);

  return (
    <section className="regional-health" aria-labelledby="regional-health-title">
      <div className="regional-health-heading">
        <div>
          <h2 id="regional-health-title">{t("regionalHealthMap")}</h2>
          <p>{t("regionalHealthIntro")}</p>
        </div>
        <span className="regional-health-note">
          <i aria-hidden="true" />
          {t("regionalNetworkCurrent")}
        </span>
      </div>

      <div className="regional-health-layout">
        <div className="regional-map-wrap">
          <div
            className="regional-map"
            role="img"
            aria-label={t("regionalMapAlt")}
            dangerouslySetInnerHTML={{ __html: uzbekistanSvg }}
          />
          <p className="regional-map-caption">{t("regionalMapCaption")}</p>
        </div>

        <article className="regional-health-details" aria-live="polite">
          <div className="regional-network-heading">
            <div>
              <span>{t("regionalNetworkLabel")}</span>
              <h3>{t("regionalNationalTotals")}</h3>
            </div>
            <span className={`regional-network-status${loadError ? " is-error" : ""}`}>
              <i aria-hidden="true" />
              {loading
                ? t("regionalNetworkLoading")
                : loadError
                  ? t("regionalNetworkUnavailable")
                  : t("regionalNetworkLoaded")}
            </span>
          </div>

          {loadError && (
            <div className="regional-network-error" role="alert">
              <p>{t("regionalNetworkLoadFailed")}</p>
              <button type="button" onClick={() => void loadSummary()}>
                {t("regionalNetworkRetry")}
              </button>
            </div>
          )}

          <dl className="regional-health-metrics">
            {metrics.map(({ key, label, Icon }) => (
              <div className={`regional-health-metric regional-metric-${key}`} key={key}>
                <dt>
                  <span className="regional-metric-icon" aria-hidden="true">
                    <Icon />
                  </span>
                  {label}
                </dt>
                <dd>
                  {summary ? numberFormat.format(summary[key]) : "—"}
                </dd>
              </div>
            ))}
          </dl>
          <p className="regional-health-source">{t("regionalNetworkSource")}</p>
        </article>
      </div>
    </section>
  );
}
