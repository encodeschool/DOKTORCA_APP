import { FormEvent, useCallback, useEffect, useState } from "react";
import { useI18n } from "../i18n";
import { api, Appointment, PrescriptionItem, VisitSummary } from "../services/api";
import MedicationNameInput from "../components/MedicationNameInput";

const EMPTY_MEDICATION: PrescriptionItem = {
  name: "",
  dose: "",
  frequency: "",
  duration: "",
  instructions: "",
};
const EMPTY_SUMMARY: VisitSummary = {
  visitSummary: "",
  diagnosis: "",
  treatmentPlan: "",
  followUp: "",
};

function messageOf(error: unknown, fallback: string): string {
  return typeof error === "object" && error !== null && "message" in error
    && typeof error.message === "string" ? error.message : fallback;
}

function isBookedForAnotherMember(appointment: Appointment): appointment is Appointment & { memberName: string } {
  return Boolean(appointment.memberName && appointment.memberRelation !== "SELF");
}

export default function AppointmentsPage() {
  const { t, lang } = useI18n();
  const [items, setItems] = useState<Appointment[]>([]);
  const [loading, setLoading] = useState(true);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [editing, setEditing] = useState<Appointment | null>(null);
  const [viewing, setViewing] = useState<Appointment | null>(null);
  const [summary, setSummary] = useState<VisitSummary>(EMPTY_SUMMARY);

  const load = useCallback(async () => {
    setError(null);
    setLoading(true);
    try {
      setItems(await api.doctorAppointments());
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    } finally {
      setLoading(false);
    }
  }, [t]);

  useEffect(() => { void load(); }, [load]);
  useEffect(() => {
    if (!editing && !viewing) return;
    const closeOnEscape = (event: KeyboardEvent) => {
      if (event.key === "Escape" && busyId === null) {
        setEditing(null);
        setViewing(null);
      }
    };
    window.addEventListener("keydown", closeOnEscape);
    return () => window.removeEventListener("keydown", closeOnEscape);
  }, [editing, viewing, busyId]);

  async function startReview(appointment: Appointment) {
    setBusyId(appointment.id);
    setError(null);
    try {
      const updated = await api.startAppointmentReview(appointment.id);
      setItems((current) => current.map((item) => item.id === updated.id ? updated : item));
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    } finally {
      setBusyId(null);
    }
  }

  function openSummaryForm(appointment: Appointment) {
    setError(null);
    setSummary(EMPTY_SUMMARY);
    setEditing(appointment);
  }

  async function submitSummary(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!editing) return;
    setBusyId(editing.id);
    setError(null);
    try {
      const updated = await api.completeAppointment(editing.id, summary);
      setItems((current) => current.map((item) => item.id === updated.id ? updated : item));
      setEditing(null);
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    } finally {
      setBusyId(null);
    }
  }

  function togglePrescription(enabled: boolean) {
    setSummary((current) => ({
      ...current,
      prescription: enabled
        ? { notes: "", items: [{ ...EMPTY_MEDICATION }] }
        : undefined,
    }));
  }

  function updateMedication(index: number, field: keyof PrescriptionItem, value: string) {
    setSummary((current) => current.prescription ? {
      ...current,
      prescription: {
        ...current.prescription,
        items: current.prescription.items.map((item, itemIndex) =>
          itemIndex === index ? { ...item, [field]: value } : item),
      },
    } : current);
  }

  function addMedication() {
    setSummary((current) => current.prescription ? {
      ...current,
      prescription: {
        ...current.prescription,
        items: [...current.prescription.items, { ...EMPTY_MEDICATION }],
      },
    } : current);
  }

  function removeMedication(index: number) {
    setSummary((current) => current.prescription && current.prescription.items.length > 1 ? {
      ...current,
      prescription: {
        ...current.prescription,
        items: current.prescription.items.filter((_, itemIndex) => itemIndex !== index),
      },
    } : current);
  }

  const lanes: { status: string; label: string }[] = [
    { status: "CONFIRMED", label: t("scheduled") },
    { status: "IN_PROGRESS", label: t("inReview") },
    { status: "COMPLETED", label: t("completed") },
  ];
  const cancelled = items.filter((appointment) => appointment.status === "CANCELLED");

  return (
    <>
      <header className="page-heading">
        <div>
          <h1>{t("appointments")}</h1>
          <p className="page-intro">{t("appointmentBoardIntro")}</p>
        </div>
        <button className="appointment-refresh" type="button" onClick={() => void load()} disabled={loading}>
          {t("refresh")}
        </button>
      </header>
      {error && !editing && <p className="directory-message error" role="alert">{error}</p>}
      {loading ? <p>{t("loading")}</p> : items.length === 0 ? (
        <p>{t("noAppointments")}</p>
      ) : (
        <div className="appointment-board">
          {lanes.map((lane) => {
            const appointments = items.filter((appointment) => appointment.status === lane.status);
            return (
              <section className="appointment-lane" key={lane.status} aria-label={lane.label}>
                <header className="appointment-lane-heading">
                  <h2>{lane.label}</h2>
                  <span>{appointments.length}</span>
                </header>
                {appointments.length === 0 ? (
                  <p className="appointment-lane-empty">{t("noAppointmentsInStage")}</p>
                ) : (
                  <div className="appointment-lane-cards">
                    {appointments.map((appointment) => {
                      const date = new Date(appointment.startsAt);
                      const bookedForAnotherMember = isBookedForAnotherMember(appointment);
                      return (
                        <article className="appointment-card" key={appointment.id}>
                          <div className="appointment-card-top">
                            <span className={`appointment-status appointment-status-${appointment.status.toLowerCase()}`}>
                              {t(lane.status === "CONFIRMED" ? "scheduled"
                                : lane.status === "IN_PROGRESS" ? "inReview" : "completed")}
                            </span>
                            <time dateTime={appointment.startsAt}>
                              {date.toLocaleString(lang, { dateStyle: "medium", timeStyle: "short" })}
                            </time>
                          </div>
                          {bookedForAnotherMember && (
                            <span className="appointment-target-label">{t("appointmentFor")}</span>
                          )}
                          <h3>{appointment.memberName ?? appointment.patientName}</h3>
                          {bookedForAnotherMember ? (
                            <div className="appointment-booked-by">
                              <span>{t("bookedBy")}: <strong>{appointment.patientName}</strong></span>
                              <a className="appointment-patient-email" href={`mailto:${appointment.patientEmail}`}>
                                {appointment.patientEmail}
                              </a>
                            </div>
                          ) : (
                            <a className="appointment-patient-email" href={`mailto:${appointment.patientEmail}`}>
                              {appointment.patientEmail}
                            </a>
                          )}
                          <p className="appointment-card-details">
                            {appointment.type} · {appointment.clinicName}
                          </p>
                          {appointment.status === "CONFIRMED" && (
                            <button className="btn appointment-card-action" type="button"
                              disabled={busyId === appointment.id}
                              onClick={() => void startReview(appointment)}>
                              {busyId === appointment.id ? t("saving") : t("startReview")}
                            </button>
                          )}
                          {appointment.status === "IN_PROGRESS" && (
                            <button className="btn appointment-card-action" type="button"
                              onClick={() => openSummaryForm(appointment)}>
                              {t("finishReview")}
                            </button>
                          )}
                          {appointment.status === "COMPLETED" && (
                            appointment.visitSummary ? (
                              <button className="appointment-card-link" type="button"
                                onClick={() => setViewing(appointment)}>
                                {t("viewSummary")}
                              </button>
                            ) : <p className="appointment-summary-missing">{t("summaryUnavailable")}</p>
                          )}
                        </article>
                      );
                    })}
                  </div>
                )}
              </section>
            );
          })}
        </div>
      )}
      {cancelled.length > 0 && (
        <details className="appointment-archive">
          <summary>{t("cancelled")} · {cancelled.length}</summary>
          <div className="appointment-archive-list">
            {cancelled.map((appointment) => {
              const bookedForAnotherMember = isBookedForAnotherMember(appointment);
              return (
                <div className="appointment-archive-item" key={appointment.id}>
                  <strong>{appointment.memberName ?? appointment.patientName}</strong>
                  {bookedForAnotherMember && (
                    <span>{t("bookedBy")}: {appointment.patientName}</span>
                  )}
                  <span>{new Date(appointment.startsAt).toLocaleString(lang, { dateStyle: "medium", timeStyle: "short" })}</span>
                  <span>{appointment.type}</span>
                </div>
              );
            })}
          </div>
        </details>
      )}
      {editing && (
        <div className="modal-backdrop" onMouseDown={(event) => {
          if (event.target === event.currentTarget && busyId !== editing.id) setEditing(null);
        }}>
          <section className="visit-summary-modal" role="dialog" aria-modal="true"
            aria-labelledby="visit-summary-title">
            <header className="visit-summary-heading">
              <div>
                {isBookedForAnotherMember(editing) ? (
                  <>
                    <p className="eyebrow">{t("appointmentFor")}: {editing.memberName}</p>
                    <p className="appointment-modal-booked-by">{t("bookedBy")}: {editing.patientName}</p>
                  </>
                ) : <p className="eyebrow">{editing.memberName ?? editing.patientName}</p>}
                <h2 id="visit-summary-title">{t("visitSummary")}</h2>
              </div>
              <button type="button" className="modal-close" aria-label={t("close")}
                onClick={() => setEditing(null)} disabled={busyId === editing.id}>×</button>
            </header>
            <p className="page-intro">{t("visitSummaryIntro")}</p>
            {error && <p className="directory-message error" role="alert">{error}</p>}
            <form className="visit-summary-form" onSubmit={submitSummary}>
              <label className="directory-field">
                <span>{t("checkupSummary")}</span>
                <textarea required maxLength={4000} rows={4} value={summary.visitSummary}
                  onChange={(event) => setSummary({ ...summary, visitSummary: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("diagnosis")}</span>
                <input maxLength={1000} value={summary.diagnosis}
                  onChange={(event) => setSummary({ ...summary, diagnosis: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("treatmentPlan")}</span>
                <textarea maxLength={4000} rows={3} value={summary.treatmentPlan}
                  onChange={(event) => setSummary({ ...summary, treatmentPlan: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("followUp")}</span>
                <input maxLength={1000} value={summary.followUp}
                  onChange={(event) => setSummary({ ...summary, followUp: event.target.value })} />
              </label>
              <section className="prescription-form-section" aria-labelledby="prescription-form-title">
                <label className="prescription-toggle">
                  <input type="checkbox" checked={!!summary.prescription}
                    onChange={(event) => togglePrescription(event.target.checked)} />
                  <span>
                    <strong id="prescription-form-title">{t("addPrescription")}</strong>
                    <small>{t("prescriptionOptional")}</small>
                  </span>
                </label>
                {summary.prescription && (
                  <div className="prescription-form-content">
                    <label className="directory-field">
                      <span>{t("prescriptionNotes")}</span>
                      <textarea maxLength={4000} rows={2} value={summary.prescription.notes}
                        onChange={(event) => setSummary({
                          ...summary,
                          prescription: { ...summary.prescription!, notes: event.target.value },
                        })} />
                    </label>
                    <div className="prescription-items-heading">
                      <h3>{t("medications")}</h3>
                      <button className="prescription-add-item" type="button" onClick={addMedication}>
                        + {t("addMedication")}
                      </button>
                    </div>
                    {summary.prescription.items.map((item, index) => (
                      <fieldset className="prescription-item-form" key={index}>
                        <legend>{t("medication")} {index + 1}</legend>
                        <button className="prescription-remove-item" type="button"
                          aria-label={`${t("removeMedication")} ${index + 1}`}
                          disabled={summary.prescription!.items.length === 1}
                          onClick={() => removeMedication(index)}>×</button>
                        <MedicationNameInput
                          className="prescription-item-name"
                          label={t("medicationName")}
                          required
                          value={item.name}
                          onChange={(value) => updateMedication(index, "name", value)}
                        />
                        <div className="prescription-item-fields">
                          <label className="directory-field">
                            <span>{t("dose")}</span>
                            <input maxLength={60} value={item.dose}
                              onChange={(event) => updateMedication(index, "dose", event.target.value)} />
                          </label>
                          <label className="directory-field">
                            <span>{t("frequency")}</span>
                            <input maxLength={60} value={item.frequency}
                              onChange={(event) => updateMedication(index, "frequency", event.target.value)} />
                          </label>
                          <label className="directory-field">
                            <span>{t("duration")}</span>
                            <input maxLength={60} value={item.duration}
                              onChange={(event) => updateMedication(index, "duration", event.target.value)} />
                          </label>
                        </div>
                        <label className="directory-field">
                          <span>{t("instructions")}</span>
                          <input maxLength={255} value={item.instructions}
                            onChange={(event) => updateMedication(index, "instructions", event.target.value)} />
                        </label>
                      </fieldset>
                    ))}
                  </div>
                )}
              </section>
              <div className="visit-summary-actions">
                <button className="appointment-refresh" type="button" disabled={busyId === editing.id}
                  onClick={() => setEditing(null)}>{t("cancel")}</button>
                <button className="btn" type="submit" disabled={busyId === editing.id}>
                  {busyId === editing.id ? t("saving") : t("saveAndComplete")}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}
      {viewing && (
        <div className="modal-backdrop" onMouseDown={(event) => {
          if (event.target === event.currentTarget) setViewing(null);
        }}>
          <section className="visit-summary-modal" role="dialog" aria-modal="true"
            aria-labelledby="visit-summary-read-title">
            <header className="visit-summary-heading">
              <div>
                {isBookedForAnotherMember(viewing) ? (
                  <>
                    <p className="eyebrow">{t("appointmentFor")}: {viewing.memberName}</p>
                    <p className="appointment-modal-booked-by">{t("bookedBy")}: {viewing.patientName}</p>
                  </>
                ) : <p className="eyebrow">{viewing.memberName ?? viewing.patientName}</p>}
                <h2 id="visit-summary-read-title">{t("visitSummary")}</h2>
              </div>
              <button type="button" className="modal-close" aria-label={t("close")}
                onClick={() => setViewing(null)}>×</button>
            </header>
            <dl className="visit-summary-details">
              <dt>{t("checkupSummary")}</dt><dd>{viewing.visitSummary}</dd>
              {viewing.diagnosis && <><dt>{t("diagnosis")}</dt><dd>{viewing.diagnosis}</dd></>}
              {viewing.treatmentPlan && <><dt>{t("treatmentPlan")}</dt><dd>{viewing.treatmentPlan}</dd></>}
              {viewing.followUp && <><dt>{t("followUp")}</dt><dd>{viewing.followUp}</dd></>}
            </dl>
            {viewing.prescription && (
              <section className="visit-prescription-summary">
                <header>
                  <h3>{t("prescription")}</h3>
                  <time dateTime={viewing.prescription.issuedAt}>
                    {new Date(viewing.prescription.issuedAt).toLocaleDateString(lang, { dateStyle: "medium" })}
                  </time>
                </header>
                {viewing.prescription.notes && <p>{viewing.prescription.notes}</p>}
                <ul>
                  {viewing.prescription.items.map((item, index) => (
                    <li key={`${item.name}-${index}`}>
                      <strong>{item.name}</strong>
                      {(item.dose || item.frequency || item.duration) && (
                        <span>{[item.dose, item.frequency, item.duration].filter(Boolean).join(" · ")}</span>
                      )}
                      {item.instructions && <small>{item.instructions}</small>}
                    </li>
                  ))}
                </ul>
              </section>
            )}
          </section>
        </div>
      )}
    </>
  );
}
