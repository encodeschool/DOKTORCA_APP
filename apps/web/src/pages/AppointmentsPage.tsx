import { FormEvent, useEffect, useState } from "react";
import { FiCalendar, FiCheckCircle, FiClock, FiMapPin, FiMessageSquare, FiStar, FiUser, FiX } from "react-icons/fi";
import { useI18n } from "../i18n";
import { api, Appointment } from "../services/api";

type AppointmentFilter = "UPCOMING" | "COMPLETED" | "CANCELLED";

/** My appointments: cancel upcoming visits and review completed ones. */
export default function AppointmentsPage() {
  const { t } = useI18n();
  const [items, setItems] = useState<Appointment[]>([]);
  const [filter, setFilter] = useState<AppointmentFilter>("UPCOMING");
  const [loading, setLoading] = useState(true);
  const [message, setMessage] = useState<string | null>(null);
  const [reviewing, setReviewing] = useState<Appointment | null>(null);
  const [rating, setRating] = useState(5);
  const [comment, setComment] = useState("");

  function load() {
    setLoading(true);
    setMessage(null);
    api.myAppointments()
      .then(setItems)
      .catch((requestError: { message: string }) => setMessage(requestError.message))
      .finally(() => setLoading(false));
  }

  useEffect(() => { load(); }, []);

  async function cancel(appointment: Appointment) {
    if (!window.confirm(t("cancelConfirm"))) return;
    try {
      await api.cancel(appointment.id);
      setMessage(t("appointmentCancelled"));
      load();
    } catch (requestError) {
      setMessage((requestError as { message: string }).message);
    }
  }

  async function submitReview(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!reviewing) return;
    try {
      await api.review(reviewing.id, rating, comment.trim());
      setMessage(t("reviewSaved"));
      setReviewing(null);
      setComment("");
      load();
    } catch (requestError) {
      setMessage((requestError as { message: string }).message);
    }
  }

  const visible = items.filter((appointment) => {
    if (filter === "UPCOMING") return appointment.status === "CONFIRMED";
    return appointment.status === filter;
  });
  const counts = {
    UPCOMING: items.filter((item) => item.status === "CONFIRMED").length,
    COMPLETED: items.filter((item) => item.status === "COMPLETED").length,
    CANCELLED: items.filter((item) => item.status === "CANCELLED").length,
  };

  return (
    <div className="records-page appointments-page">
      <header className="records-heading">
        <div>
          <span className="records-heading-icon"><FiCalendar aria-hidden="true" /></span>
          <h1>{t("appointments")}</h1>
          <p>{t("appointmentsIntro")}</p>
        </div>
        {!loading && items.length > 0 && (
          <div className="records-summary">
            <strong>{counts.UPCOMING}</strong><span>{t("upcoming")}</span>
            <strong>{counts.COMPLETED}</strong><span>{t("completed")}</span>
          </div>
        )}
      </header>
      {message && <p className="records-message" role="status">{message}</p>}
      <div className="appointment-filters" role="tablist" aria-label={t("appointments")}>
        {(["UPCOMING", "COMPLETED", "CANCELLED"] as AppointmentFilter[]).map((value) => (
          <button
            type="button"
            key={value}
            className={filter === value ? "active" : ""}
            onClick={() => setFilter(value)}
            role="tab"
            aria-selected={filter === value}
          >
            {value === "UPCOMING" ? t("upcoming") : value === "COMPLETED" ? t("completed") : t("cancelled")}
            <span>{counts[value]}</span>
          </button>
        ))}
      </div>
      {loading ? (
        <div className="records-loading"><span /><p>{t("loading")}</p></div>
      ) : visible.length === 0 ? (
        <section className="records-empty">
          <span><FiCalendar aria-hidden="true" /></span>
          <h2>{t("appointmentsEmptyTitle")}</h2>
          <p>{t("appointmentsEmptyText")}</p>
        </section>
      ) : (
        <div className="appointment-list">
          {visible.map((appointment) => {
            const when = new Date(appointment.startsAt);
            const status = appointment.status === "CONFIRMED" ? "confirmed" : appointment.status === "COMPLETED" ? "completed" : "cancelled";
            return (
              <article className={`appointment-record appointment-${status}`} key={appointment.id}>
                <div className="appointment-date">
                  <span>{when.toLocaleDateString(undefined, { month: "short" })}</span>
                  <strong>{when.getDate()}</strong>
                  <small>{when.toLocaleTimeString(undefined, { hour: "2-digit", minute: "2-digit" })}</small>
                </div>
                <div className="appointment-record-content">
                  <div className="appointment-record-heading">
                    <div>
                      <span className={`appointment-status appointment-status-${status}`}>
                        {status === "confirmed" ? <FiClock aria-hidden="true" /> : status === "completed" ? <FiCheckCircle aria-hidden="true" /> : <FiX aria-hidden="true" />}
                        {status === "confirmed" ? t("confirmed") : status === "completed" ? t("completed") : t("cancelled")}
                      </span>
                      <h2>{appointment.doctorName}</h2>
                    </div>
                  </div>
                  <div className="appointment-details">
                    <span><FiMapPin aria-hidden="true" />{appointment.clinicName}</span>
                    <span><FiCalendar aria-hidden="true" />{appointment.type === "ONLINE" ? t("online") : t("inPerson")}</span>
                    {appointment.memberName && appointment.memberRelation !== "SELF" && (
                      <span><FiUser aria-hidden="true" />{t("appointmentFor")}: {appointment.memberName}</span>
                    )}
                  </div>
                  <div className="appointment-actions">
                    {appointment.status === "CONFIRMED" && (
                      <button className="btn danger" type="button" onClick={() => void cancel(appointment)}><FiX aria-hidden="true" />{t("cancel")}</button>
                    )}
                    {appointment.status === "COMPLETED" && (
                      <button className="btn" type="button" onClick={() => { setReviewing(appointment); setRating(5); }}><FiStar aria-hidden="true" />{t("review")}</button>
                    )}
                  </div>
                </div>
              </article>
            );
          })}
        </div>
      )}
      {reviewing && (
        <div className="review-dialog-backdrop" role="presentation" onMouseDown={(event) => {
          if (event.target === event.currentTarget) setReviewing(null);
        }}>
          <form className="review-dialog" onSubmit={submitReview}>
            <div className="review-dialog-heading">
              <span><FiMessageSquare aria-hidden="true" /></span>
              <div><h2>{t("reviewDialogTitle")}</h2><p>{reviewing.doctorName}</p></div>
              <button type="button" aria-label={t("cancel")} onClick={() => setReviewing(null)}><FiX aria-hidden="true" /></button>
            </div>
            <label>
              <span>{t("rating")}</span>
              <select value={rating} onChange={(event) => setRating(Number(event.target.value))}>
                {[5, 4, 3, 2, 1].map((value) => <option value={value} key={value}>{value} ★</option>)}
              </select>
            </label>
            <label>
              <span>{t("comment")}</span>
              <textarea value={comment} onChange={(event) => setComment(event.target.value)} rows={4} />
            </label>
            <button className="btn" type="submit"><FiStar aria-hidden="true" />{t("reviewSubmit")}</button>
          </form>
        </div>
      )}
    </div>
  );
}
