import { FiActivity, FiCalendar, FiFileText, FiUsers } from "react-icons/fi";
import { useI18n } from "../i18n";
import { Appointment, JourneyStep } from "../services/api";

interface Props {
  familyCount: number;
  appointments: Appointment[];
  prescriptionsCount: number;
  timelineCount: number;
  journey: JourneyStep[];
}

export default function DashboardOverview({
  familyCount,
  appointments,
  prescriptionsCount,
  timelineCount,
  journey,
}: Props) {
  const { t } = useI18n();
  const completed = appointments.filter((item) => item.status === "COMPLETED").length;
  const confirmed = appointments.filter((item) => item.status === "CONFIRMED").length;
  const cancelled = appointments.filter((item) => item.status === "CANCELLED").length;
  const statusCounts = [
    { key: "completed", label: t("completed"), value: completed, color: "var(--teal)" },
    { key: "confirmed", label: t("confirmed"), value: confirmed, color: "var(--citron)" },
    { key: "cancelled", label: t("cancelled"), value: cancelled, color: "var(--danger)" },
  ];
  const maxStatus = Math.max(...statusCounts.map((item) => item.value), 1);
  const doneSteps = journey.filter((item) => item.state === "DONE").length;
  const currentSteps = journey.filter((item) => item.state === "CURRENT").length;
  const progress = journey.length === 0 ? 0 : Math.round((doneSteps / journey.length) * 100);
  const doneEnd = journey.length === 0 ? 0 : (doneSteps / journey.length) * 100;
  const currentEnd = journey.length === 0 ? doneEnd : doneEnd + (currentSteps / journey.length) * 100;

  return (
    <section className="dashboard-overview" aria-labelledby="dashboard-title">
      <div className="dashboard-heading">
        <div>
          <h2 id="dashboard-title">{t("dashboard")}</h2>
          <p>{t("dashboardIntro")}</p>
        </div>
      </div>
      <div className="dashboard-stats">
        <article className="dashboard-stat">
          <span className="dashboard-stat-icon"><FiUsers aria-hidden="true" /></span>
          <div><strong>{familyCount}</strong><span>{t("familyMembers")}</span></div>
        </article>
        <article className="dashboard-stat">
          <span className="dashboard-stat-icon"><FiCalendar aria-hidden="true" /></span>
          <div><strong>{appointments.length}</strong><span>{t("appointments")}</span></div>
        </article>
        <article className="dashboard-stat">
          <span className="dashboard-stat-icon"><FiFileText aria-hidden="true" /></span>
          <div><strong>{prescriptionsCount}</strong><span>{t("prescriptions")}</span></div>
        </article>
        <article className="dashboard-stat">
          <span className="dashboard-stat-icon"><FiActivity aria-hidden="true" /></span>
          <div><strong>{timelineCount}</strong><span>{t("timelineEvents")}</span></div>
        </article>
      </div>
      <div className="dashboard-charts">
        <article className="dashboard-chart-card">
          <div className="dashboard-chart-heading">
            <div><h3>{t("appointmentStatus")}</h3><p>{t("appointmentStatusIntro")}</p></div>
          </div>
          <div className="dashboard-bars" aria-label={t("appointmentStatus")}>
            {statusCounts.map((item) => (
              <div className="dashboard-bar-column" key={item.key}>
                <span className="dashboard-bar-value">{item.value}</span>
                <div className="dashboard-bar-track">
                  <span
                    className="dashboard-bar-fill"
                    style={{ height: `${Math.max(item.value === 0 ? 0 : 12, (item.value / maxStatus) * 100)}%`, background: item.color }}
                  />
                </div>
                <span className="dashboard-bar-label">{item.label}</span>
              </div>
            ))}
          </div>
        </article>
        <article className="dashboard-chart-card dashboard-progress-card">
          <div className="dashboard-chart-heading">
            <div><h3>{t("careProgress")}</h3><p>{t("careProgressIntro")}</p></div>
          </div>
          <div className="dashboard-progress-content">
            <div
              className="dashboard-progress-ring"
              style={{
                background: `conic-gradient(var(--teal) 0 ${doneEnd}%, var(--citron) ${doneEnd}% ${currentEnd}%, var(--line) ${currentEnd}% 100%)`,
              }}
            >
              <span><strong>{progress}%</strong><small>{t("completed")}</small></span>
            </div>
            <div className="dashboard-progress-legend">
              <span><i className="dashboard-legend-done" />{doneSteps} {t("completed")}</span>
              <span><i className="dashboard-legend-current" />{currentSteps} {t("current")}</span>
              <span><i className="dashboard-legend-todo" />{Math.max(journey.length - doneSteps - currentSteps, 0)} {t("journeyUpcoming")}</span>
            </div>
          </div>
        </article>
      </div>
    </section>
  );
}
