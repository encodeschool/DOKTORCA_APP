import { KeyboardEvent, MouseEvent, useEffect, useRef, useState } from "react";
import { useI18n } from "../i18n";
import uzbekistanSvg from "../../../shared/uzbekistan.svg?raw";

interface RegionDetails {
  names: { en: string; ru: string; uz: string };
  healthScore: number;
  illnessRate: number;
  happyPeople: number;
  facilities: number;
  clinics: number;
  pharmacies: number;
  doctors: number;
  appUsers: number;
  wristUsers: number;
}

const REGION_DETAILS: Record<string, RegionDetails> = {
  "uz-an": { names: { en: "Andijan", ru: "Андижан", uz: "Andijon" }, healthScore: 84, illnessRate: 25, happyPeople: 87, facilities: 67, clinics: 24, pharmacies: 19, doctors: 121, appUsers: 3420, wristUsers: 418 },
  "uz-bu": { names: { en: "Bukhara", ru: "Бухара", uz: "Buxoro" }, healthScore: 72, illnessRate: 39, happyPeople: 74, facilities: 53, clinics: 18, pharmacies: 15, doctors: 96, appUsers: 2180, wristUsers: 257 },
  "uz-ji": { names: { en: "Jizzakh", ru: "Джизак", uz: "Jizzax" }, healthScore: 77, illnessRate: 33, happyPeople: 79, facilities: 44, clinics: 15, pharmacies: 13, doctors: 79, appUsers: 1640, wristUsers: 188 },
  "uz-qa": { names: { en: "Kashkadarya", ru: "Кашкадарья", uz: "Qashqadaryo" }, healthScore: 76, illnessRate: 35, happyPeople: 78, facilities: 62, clinics: 21, pharmacies: 17, doctors: 112, appUsers: 2860, wristUsers: 329 },
  "uz-nw": { names: { en: "Navoi", ru: "Навои", uz: "Navoiy" }, healthScore: 81, illnessRate: 28, happyPeople: 84, facilities: 48, clinics: 17, pharmacies: 14, doctors: 86, appUsers: 1920, wristUsers: 221 },
  "uz-ng": { names: { en: "Namangan", ru: "Наманган", uz: "Namangan" }, healthScore: 79, illnessRate: 31, happyPeople: 82, facilities: 59, clinics: 20, pharmacies: 16, doctors: 106, appUsers: 2710, wristUsers: 311 },
  "uz-sa": { names: { en: "Samarkand", ru: "Самарканд", uz: "Samarqand" }, healthScore: 86, illnessRate: 24, happyPeople: 89, facilities: 91, clinics: 31, pharmacies: 26, doctors: 164, appUsers: 4210, wristUsers: 536 },
  "uz-su": { names: { en: "Surkhandarya", ru: "Сурхандарья", uz: "Surxondaryo" }, healthScore: 73, illnessRate: 38, happyPeople: 75, facilities: 51, clinics: 17, pharmacies: 15, doctors: 92, appUsers: 1980, wristUsers: 226 },
  "uz-si": { names: { en: "Syrdarya", ru: "Сырдарья", uz: "Sirdaryo" }, healthScore: 83, illnessRate: 26, happyPeople: 86, facilities: 39, clinics: 13, pharmacies: 11, doctors: 70, appUsers: 1470, wristUsers: 173 },
  "uz-to": { names: { en: "Tashkent Region", ru: "Ташкентская область", uz: "Toshkent viloyati" }, healthScore: 88, illnessRate: 21, happyPeople: 91, facilities: 112, clinics: 38, pharmacies: 31, doctors: 201, appUsers: 5980, wristUsers: 774 },
  "uz-fa": { names: { en: "Fergana", ru: "Фергана", uz: "Farg‘ona" }, healthScore: 82, illnessRate: 27, happyPeople: 85, facilities: 78, clinics: 27, pharmacies: 22, doctors: 140, appUsers: 3850, wristUsers: 472 },
  "uz-xo": { names: { en: "Khorezm", ru: "Хорезм", uz: "Xorazm" }, healthScore: 74, illnessRate: 37, happyPeople: 76, facilities: 42, clinics: 14, pharmacies: 12, doctors: 76, appUsers: 1810, wristUsers: 205 },
  "uz-qr": { names: { en: "Karakalpakstan", ru: "Каракалпакстан", uz: "Qoraqalpog‘iston" }, healthScore: 68, illnessRate: 42, happyPeople: 71, facilities: 36, clinics: 12, pharmacies: 10, doctors: 65, appUsers: 1530, wristUsers: 171 },
  "uz-tk": { names: { en: "Tashkent City", ru: "Ташкент", uz: "Toshkent shahri" }, healthScore: 92, illnessRate: 18, happyPeople: 93, facilities: 167, clinics: 56, pharmacies: 47, doctors: 298, appUsers: 8240, wristUsers: 1106 },
};

function scoreColor(score: number) {
  if (score >= 82) return "#0c8176";
  if (score >= 72) return "#d5e77a";
  return "#b83c4a";
}

export default function UzbekistanMap() {
  const { lang, t } = useI18n();
  const mapRef = useRef<HTMLDivElement>(null);
  const [selectedId, setSelectedId] = useState("uz-tk");
  const selected = REGION_DETAILS[selectedId] ?? REGION_DETAILS["uz-tk"];
  const name = selected.names[lang];

  useEffect(() => {
    const container = mapRef.current;
    if (!container) return;
    container.querySelectorAll<SVGPathElement>("path[id]").forEach((path) => {
      const details = REGION_DETAILS[path.id];
      if (!details) return;
      path.classList.add("regional-map-region");
      path.tabIndex = 0;
      path.setAttribute("role", "button");
      path.setAttribute("aria-label", `${details.names[lang]}: ${details.healthScore}`);
      path.setAttribute("aria-checked", path.id === selectedId ? "true" : "false");
      path.style.fill = scoreColor(details.healthScore);
      path.classList.toggle("is-selected", path.id === selectedId);
    });
  }, [lang, selectedId]);

  function selectFromEvent(event: MouseEvent<HTMLDivElement>) {
    const path = (event.target as Element).closest<SVGPathElement>("path[id]");
    if (path && REGION_DETAILS[path.id]) setSelectedId(path.id);
  }

  function selectFromKeyboard(event: KeyboardEvent<HTMLDivElement>) {
    const path = (event.target as Element).closest<SVGPathElement>("path[id]");
    if (path && REGION_DETAILS[path.id] && (event.key === "Enter" || event.key === " ")) {
      event.preventDefault();
      setSelectedId(path.id);
    }
  }

  return (
    <section className="regional-health" aria-labelledby="regional-health-title">
      <div className="regional-health-heading">
        <div>
          <h2 id="regional-health-title">{t("regionalHealthMap")}</h2>
          <p>{t("regionalHealthIntro")}</p>
        </div>
        <span className="regional-health-note">{t("regionalIllustrative")}</span>
      </div>
      <div className="regional-health-layout">
        <div className="regional-map-wrap">
          <div
            ref={mapRef}
            className="regional-map"
            role="group"
            aria-label={t("regionalHealthMap")}
            onClick={selectFromEvent}
            onKeyDown={selectFromKeyboard}
            dangerouslySetInnerHTML={{ __html: uzbekistanSvg }}
          />
          <div className="regional-health-legend" aria-label={t("regionalLegend")}>
            <span><i className="regional-legend-healthy" />{t("regionalLegendHealthy")}</span>
            <span><i className="regional-legend-watch" />{t("regionalLegendWatch")}</span>
            <span><i className="regional-legend-attention" />{t("regionalLegendAttention")}</span>
          </div>
        </div>
        <article className="regional-health-details" aria-live="polite">
          <span className="regional-health-kicker">{name}</span>
          <div className="regional-health-score">
            <strong>{selected.healthScore}</strong>
            <span>{t("regionalHealthScore")}</span>
          </div>
          <div className="regional-health-metrics">
            <div><span>{t("regionalClinics")}</span><strong>{selected.clinics}</strong></div>
            <div><span>{t("regionalPharmacies")}</span><strong>{selected.pharmacies}</strong></div>
            <div><span>{t("regionalDoctors")}</span><strong>{selected.doctors}</strong></div>
            <div><span>{t("regionalAppUsers")}</span><strong>{selected.appUsers.toLocaleString()}</strong></div>
            <div><span>{t("regionalWristUsers")}</span><strong>{selected.wristUsers.toLocaleString()}</strong></div>
          </div>
          <p>{t("regionalHealthDetails")}</p>
        </article>
      </div>
    </section>
  );
}
