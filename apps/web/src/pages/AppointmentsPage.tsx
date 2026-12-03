import { useEffect, useState } from "react";
import { useI18n } from "../i18n";
import { api, Appointment } from "../services/api";

/** My appointments: cancel upcoming visits and review completed ones. */
export default function AppointmentsPage() {
  const { t } = useI18n();
  const [items, setItems] = useState<Appointment[]>([]);
  const [message, setMessage] = useState<string | null>(null);
  const load = () => api.myAppointments().then(setItems).catch((e: { message: string }) => setMessage(e.message));
  useEffect(() => { load(); }, []);

  async function review(id: string) {
    const rating = Number(window.prompt(`${t("rating")} 1-5`, "5"));
    if (!rating) return;
    const comment = window.prompt(t("comment"), "") ?? "";
    try { await api.review(id, rating, comment); setMessage("✓"); }
    catch (e) { setMessage((e as { message: string }).message); }
  }

  return (
    <>
      <h1>{t("appointments")}</h1>
      {message && <p role="status">{message}</p>}
      {items.length === 0 && <p className="muted">{t("noData")}</p>}
      <div className="grid">
        {items.map((a) => (
          <div className="card" key={a.id}>
            <h3 style={{ margin: 0 }}>{a.doctorName}</h3>
            {a.memberName && a.memberRelation !== "SELF" && (
              <p className="appointment-for-member">{t("appointmentFor")}: <strong>{a.memberName}</strong></p>
            )}
            <p className="muted">{a.clinicName} · {a.type} · {a.status}</p>
            <p>{new Date(a.startsAt).toLocaleString()}</p>
            <div className="row">
              {a.status === "CONFIRMED" && <button className="btn danger" onClick={() => api.cancel(a.id).then(load)}>{t("cancel")}</button>}
              {a.status === "COMPLETED" && <button className="btn" onClick={() => review(a.id)}>{t("review")}</button>}
            </div>
          </div>
        ))}
      </div>
    </>
  );
}
