import { FormEvent, useEffect, useMemo, useRef, useState } from "react";
import { useI18n } from "../i18n";
import { api, Patient, PrescriptionItem, TimelineEvent } from "../services/api";
import MedicationNameInput from "../components/MedicationNameInput";

type PatientTab = "timeline" | "prescription";
type TimelineState = "idle" | "loading" | "ready" | "consent" | "error";
interface PrescriptionDraft { notes: string; medications: PrescriptionItem[] }
const EMPTY_MEDICATION: PrescriptionItem = { name: "", dose: "", frequency: "", duration: "", instructions: "" };

function getErrorCode(error: unknown): string | undefined {
  return typeof error === "object" && error !== null && "code" in error
    && typeof error.code === "string" ? error.code : undefined;
}

function getErrorMessage(error: unknown, fallback: string): string {
  return typeof error === "object" && error !== null && "message" in error
    && typeof error.message === "string" ? error.message : fallback;
}

function initials(name: string): string {
  return name.trim().split(/\s+/).slice(0, 2).map((part) => part[0]).join("").toUpperCase();
}

function timelineType(type: string, t: ReturnType<typeof useI18n>["t"]): string {
  switch (type) {
    case "APPOINTMENT": return t("eventAppointment");
    case "VISIT_SUMMARY": return t("eventVisitSummary");
    case "PRESCRIPTION": return t("eventPrescription");
    case "VACCINATION": return t("eventVaccination");
    case "MEASUREMENT": return t("eventMeasurement");
    case "DOCUMENT": return t("eventDocument");
    default: return type.replace(/_/g, " ").toLowerCase();
  }
}

function TimelineIcon({ type }: { type: string }) {
  const common = { fill: "none", stroke: "currentColor", strokeWidth: 1.8, strokeLinecap: "round" as const, strokeLinejoin: "round" as const };
  switch (type) {
    case "APPOINTMENT":
      return <svg viewBox="0 0 24 24" aria-hidden="true"><rect x="4" y="6" width="16" height="15" rx="2" {...common} /><path d="M8 3v6m8-6v6M4 10h16" {...common} /><path d="m9 15 2 2 4-4" {...common} /></svg>;
    case "VISIT_SUMMARY":
      return <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M8 4H5v4a7 7 0 0 0 14 0V4h-3M8 4v4m8-4v4M12 15v2a4 4 0 0 0 8 0v-1" {...common} /><circle cx="20" cy="14" r="1" {...common} /></svg>;
    case "PRESCRIPTION":
      return <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M7 3h8l4 4v13a1 1 0 0 1-1 1H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2Z" {...common} /><path d="M14 3v5h5m-10 4h6m-6 4h6" {...common} /></svg>;
    case "VACCINATION":
      return <svg viewBox="0 0 24 24" aria-hidden="true"><path d="m14 4 6 6M16 2l6 6M13 7l4 4M5 15l7-7 4 4-7 7H5v-4ZM3 21l4-4" {...common} /></svg>;
    case "MEASUREMENT":
      return <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M20.8 8.8c0 5.2-8.8 11-8.8 11s-8.8-5.8-8.8-11A4.8 4.8 0 0 1 12 6.4a4.8 4.8 0 0 1 8.8 2.4Z" {...common} /><path d="M8 12h2l1-2 2 4 1-2h2" {...common} /></svg>;
    default:
      return <svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="9" {...common} /><path d="M12 7v5l3 2" {...common} /></svg>;
  }
}

function TimelineFeed({ events, state, error, lang, t, onRetry }: {
  events: TimelineEvent[];
  state: TimelineState;
  error: string | null;
  lang: string;
  t: ReturnType<typeof useI18n>["t"];
  onRetry: () => void;
}) {
  if (state === "loading") {
    return <div className="patient-state" role="status"><span className="patient-loading-mark" />{t("loadingTimeline")}</div>;
  }

  if (state === "consent") {
    return (
      <div className="patient-state patient-consent-state">
        <span className="patient-state-symbol" aria-hidden="true">⌁</span>
        <h3>{t("timelineConsentTitle")}</h3>
        <p>{t("timelineConsentText")}</p>
        <p className="patient-state-note">{t("timelineConsentNote")}</p>
      </div>
    );
  }

  if (state === "error") {
    return (
      <div className="patient-state patient-error-state" role="alert">
        <h3>{t("timelineLoadError")}</h3>
        <p>{error}</p>
        <button type="button" className="patient-secondary-button" onClick={onRetry}>{t("tryAgain")}</button>
      </div>
    );
  }

  if (events.length === 0) {
    return (
      <div className="patient-state">
        <span className="patient-state-symbol" aria-hidden="true">+</span>
        <h3>{t("timelineEmptyTitle")}</h3>
        <p>{t("timelineEmptyText")}</p>
      </div>
    );
  }

  return (
    <ol className="patient-timeline">
      {events.map((event) => {
        const date = new Date(event.occurredAt);
        return (
          <li className={`patient-timeline-item patient-event-${event.type.toLowerCase().replace(/_/g, "-")}`} key={event.id}>
            <span className="patient-timeline-icon"><TimelineIcon type={event.type} /></span>
            <article className="patient-timeline-entry">
              <div className="patient-timeline-meta">
                <span className="patient-event-type">{timelineType(event.type, t)}</span>
                <time dateTime={event.occurredAt}>
                  {new Intl.DateTimeFormat(lang, { dateStyle: "medium", timeStyle: "short" }).format(date)}
                </time>
              </div>
              <h3>{event.title}</h3>
              {event.details && <p>{event.details}</p>}
            </article>
          </li>
        );
      })}
    </ol>
  );
}

export default function PatientsPage() {
  const { t, lang } = useI18n();
  const [patients, setPatients] = useState<Patient[]>([]);
  const [selected, setSelected] = useState<Patient | null>(null);
  const [search, setSearch] = useState("");
  const [tab, setTab] = useState<PatientTab>("timeline");
  const [timeline, setTimeline] = useState<TimelineEvent[]>([]);
  const [timelineState, setTimelineState] = useState<TimelineState>("idle");
  const [timelineError, setTimelineError] = useState<string | null>(null);
  const [patientsError, setPatientsError] = useState<string | null>(null);
  const [loadingPatients, setLoadingPatients] = useState(true);
  const [medications, setMedications] = useState<PrescriptionItem[]>([{ ...EMPTY_MEDICATION }]);
  const [prescriptionNotes, setPrescriptionNotes] = useState("");
  const [prescriptionDrafts, setPrescriptionDrafts] = useState<Record<string, PrescriptionDraft>>({});
  const [prescriptionError, setPrescriptionError] = useState<string | null>(null);
  const [prescriptionSuccess, setPrescriptionSuccess] = useState(false);
  const [savingPrescription, setSavingPrescription] = useState(false);
  const timelineRequest = useRef(0);

  useEffect(() => {
    let active = true;
    api.patients()
      .then((data) => {
        if (!active) return;
        setPatients(data);
        setSelected(data[0] ?? null);
      })
      .catch((error: unknown) => {
        if (active) setPatientsError(getErrorMessage(error, t("requestFailed")));
      })
      .finally(() => { if (active) setLoadingPatients(false); });
    return () => { active = false; };
  }, [t]);

  useEffect(() => {
    if (!selected) {
      setTimeline([]);
      setTimelineState("idle");
      return;
    }

    const requestId = ++timelineRequest.current;
    setTimeline([]);
    setTimelineError(null);
    setTimelineState("loading");
    api.patientTimeline(selected.id)
      .then((events) => {
        if (requestId !== timelineRequest.current) return;
        setTimeline([...events].sort((a, b) => Date.parse(b.occurredAt) - Date.parse(a.occurredAt)));
        setTimelineState("ready");
      })
      .catch((error: unknown) => {
        if (requestId !== timelineRequest.current) return;
        if (getErrorCode(error) === "CONSENT_REQUIRED") {
          setTimelineState("consent");
          return;
        }
        setTimelineError(getErrorMessage(error, t("requestFailed")));
        setTimelineState("error");
      });

    return () => {
      if (requestId === timelineRequest.current) timelineRequest.current += 1;
    };
  }, [selected, t]);

  const visiblePatients = useMemo(() => {
    const normalized = search.trim().toLocaleLowerCase();
    if (!normalized) return patients;
    return patients.filter((patient) =>
      `${patient.fullName} ${patient.email}`.toLocaleLowerCase().includes(normalized));
  }, [patients, search]);

  async function reloadTimeline() {
    if (!selected) return;
    const requestId = ++timelineRequest.current;
    setTimelineState("loading");
    setTimelineError(null);
    try {
      const events = await api.patientTimeline(selected.id);
      if (requestId !== timelineRequest.current) return;
      setTimeline([...events].sort((a, b) => Date.parse(b.occurredAt) - Date.parse(a.occurredAt)));
      setTimelineState("ready");
    } catch (error: unknown) {
      if (requestId !== timelineRequest.current) return;
      if (getErrorCode(error) === "CONSENT_REQUIRED") {
        setTimelineState("consent");
      } else {
        setTimelineError(getErrorMessage(error, t("requestFailed")));
        setTimelineState("error");
      }
    }
  }

  function selectPatient(patient: Patient) {
    if (patient.id === selected?.id || savingPrescription) return;
    if (selected) {
      setPrescriptionDrafts((current) => ({
        ...current,
        [selected.id]: {
          notes: prescriptionNotes,
          medications: medications.map((medication) => ({ ...medication })),
        },
      }));
    }
    const draft = prescriptionDrafts[patient.id];
    setSelected(patient);
    setTab("timeline");
    setTimelineState("loading");
    setMedications(draft?.medications.map((medication) => ({ ...medication })) ?? [{ ...EMPTY_MEDICATION }]);
    setPrescriptionNotes(draft?.notes ?? "");
    setPrescriptionError(null);
    setPrescriptionSuccess(false);
  }

  function updateMedication(index: number, field: keyof PrescriptionItem, value: string) {
    setMedications((current) => current.map((item, itemIndex) =>
      itemIndex === index ? { ...item, [field]: value } : item));
  }

  function addMedication() {
    setMedications((current) => [...current, { ...EMPTY_MEDICATION }]);
  }

  function removeMedication(index: number) {
    setMedications((current) => current.length > 1
      ? current.filter((_, itemIndex) => itemIndex !== index) : current);
  }

  async function prescribe(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!selected || savingPrescription) return;
    setSavingPrescription(true);
    setPrescriptionError(null);
    setPrescriptionSuccess(false);
    try {
      await api.prescribe(selected.id, prescriptionNotes.trim(), medications.map((item) => ({
        name: item.name.trim(),
        dose: item.dose.trim(),
        frequency: item.frequency.trim(),
        duration: item.duration.trim(),
        instructions: item.instructions.trim(),
      })));
      setPrescriptionSuccess(true);
      setMedications([{ ...EMPTY_MEDICATION }]);
      setPrescriptionNotes("");
      setPrescriptionDrafts((current) => {
        const next = { ...current };
        delete next[selected.id];
        return next;
      });
      void reloadTimeline();
    } catch (error: unknown) {
      setPrescriptionError(getErrorMessage(error, t("requestFailed")));
    } finally {
      setSavingPrescription(false);
    }
  }

  return (
    <div className="patients-workspace">
      <header className="page-heading patients-page-heading">
        <div>
          <h1>{t("patients")}</h1>
          <p className="page-intro">{t("patientsIntro")}</p>
        </div>
        <span className="patients-total">{patients.length} {t("patients")}</span>
      </header>

      <div className="patients-layout">
        <aside className="patients-rail" aria-label={t("patients")}>
          <div className="patients-rail-heading">
            <h2>{t("patientList")}</h2>
            <span>{patients.length}</span>
          </div>
          <label className="patients-search">
            <span className="visually-hidden">{t("searchPatients")}</span>
            <svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="10.8" cy="10.8" r="6.8" /><path d="m16 16 5 5" /></svg>
            <input type="search" value={search} onChange={(event) => setSearch(event.target.value)}
              placeholder={t("searchPatients")} />
          </label>

          {loadingPatients ? (
            <p className="patients-list-message">{t("loading")}</p>
          ) : patientsError ? (
            <p className="patients-list-error" role="alert">{patientsError}</p>
          ) : visiblePatients.length === 0 ? (
            <p className="patients-list-message">{search ? t("noPatientsMatch") : t("noPatientsYet")}</p>
          ) : (
            <div className="patients-list">
              {visiblePatients.map((patient) => (
                <button type="button" className={`patient-list-item${selected?.id === patient.id ? " selected" : ""}`}
                  key={patient.id} onClick={() => selectPatient(patient)} disabled={savingPrescription}
                  aria-current={selected?.id === patient.id ? "true" : undefined}>
                  <span className="patient-avatar">{initials(patient.fullName)}</span>
                  <span className="patient-list-copy">
                    <strong>{patient.fullName}</strong>
                    <small>{patient.email}</small>
                  </span>
                  <span className="patient-list-chevron" aria-hidden="true">›</span>
                </button>
              ))}
            </div>
          )}
        </aside>

        <section className="patient-chart" aria-label={selected?.fullName ?? t("patient")}>
          {!selected ? (
            <div className="patient-chart-empty">
              <span className="patient-state-symbol" aria-hidden="true">+</span>
              <h2>{patientsError ? t("patientListUnavailable") : t("selectPatient")}</h2>
              <p>{patientsError || t("selectPatientIntro")}</p>
            </div>
          ) : (
            <>
              <header className="patient-chart-header">
                <span className="patient-avatar patient-avatar-large">{initials(selected.fullName)}</span>
                <div className="patient-chart-identity">
                  <h2>{selected.fullName}</h2>
                  <p>{selected.email}</p>
                </div>
                <span className="patient-chart-mark" aria-hidden="true">
                  <svg viewBox="0 0 24 24"><path d="M12 21s-8-4.5-8-11a4.5 4.5 0 0 1 8-2.8A4.5 4.5 0 0 1 20 10c0 6.5-8 11-8 11Z" /><path d="M8 12h2l1.2-2.4L13 15l1.2-3H16" /></svg>
                </span>
              </header>

              {prescriptionSuccess && (
                <div className="patient-feedback patient-feedback-success" role="status">
                  <span aria-hidden="true">✓</span>
                  <div><strong>{t("prescriptionSent")}</strong><p>{t("prescriptionSentDetail")}</p></div>
                  <button type="button" aria-label={t("dismiss")} onClick={() => setPrescriptionSuccess(false)}>×</button>
                </div>
              )}

              <div className="patient-tabs" role="tablist" aria-label={t("patientRecordSections")}>
                <button type="button" role="tab" id="patient-timeline-tab" aria-selected={tab === "timeline"}
                  aria-controls="patient-timeline-panel" className={tab === "timeline" ? "active" : ""}
                  onClick={() => setTab("timeline")}>
                  <span>{t("timeline")}</span>
                  {timelineState === "ready" && <small>{timeline.length}</small>}
                </button>
                <button type="button" role="tab" id="patient-prescription-tab" aria-selected={tab === "prescription"}
                  aria-controls="patient-prescription-panel" className={tab === "prescription" ? "active" : ""}
                  onClick={() => { setTab("prescription"); setPrescriptionError(null); }}>
                  <span>{t("writePrescription")}</span>
                </button>
              </div>

              {tab === "timeline" ? (
                <section id="patient-timeline-panel" className="patient-tab-panel" role="tabpanel"
                  aria-labelledby="patient-timeline-tab">
                  <div className="patient-section-heading">
                    <div><h3>{t("healthTimeline")}</h3><p>{t("healthTimelineIntro")}</p></div>
                    {timelineState === "ready" && timeline.length > 0 && (
                      <span className="patient-record-count">{timeline.length} {t("records")}</span>
                    )}
                  </div>
                  <TimelineFeed events={timeline} state={timelineState} error={timelineError}
                    lang={lang} t={t} onRetry={() => void reloadTimeline()} />
                </section>
              ) : (
                <section id="patient-prescription-panel" className="patient-tab-panel" role="tabpanel"
                  aria-labelledby="patient-prescription-tab">
                  <div className="patient-section-heading">
                    <div><h3>{t("newPrescription")}</h3><p>{t("newPrescriptionIntro")}</p></div>
                    <span className="prescription-required-mark"><i />{t("requiredMedicationName")}</span>
                  </div>
                  {prescriptionError && <p className="patient-feedback patient-feedback-error" role="alert">{prescriptionError}</p>}
                  <form className="patient-prescription-form" onSubmit={prescribe}>
                    <fieldset className="patient-prescription-controls" disabled={savingPrescription}>
                    <label className="patient-form-field">
                      <span>{t("prescriptionNotes")} <small>{t("optional")}</small></span>
                      <textarea rows={2} maxLength={1000} value={prescriptionNotes}
                        onChange={(event) => setPrescriptionNotes(event.target.value)}
                        placeholder={t("prescriptionNotesHint")} />
                    </label>

                    <div className="patient-medications-heading">
                      <div><h4>{t("medications")}</h4><p>{t("medicationsIntro")}</p></div>
                      <button type="button" className="patient-add-medication" onClick={addMedication}>
                        <span aria-hidden="true">+</span>{t("addMedication")}
                      </button>
                    </div>

                    <div className="patient-medication-list">
                      {medications.map((medication, index) => (
                        <fieldset className="patient-medication" key={index}>
                          <legend>{t("medication")} {index + 1}</legend>
                          {medications.length > 1 && (
                            <button type="button" className="patient-remove-medication"
                              aria-label={`${t("removeMedication")} ${index + 1}`}
                              onClick={() => removeMedication(index)}>×</button>
                          )}
                          <MedicationNameInput
                            className="patient-form-field patient-medication-name"
                            label={t("medicationName")}
                            required
                            value={medication.name}
                            onChange={(value) => updateMedication(index, "name", value)}
                          />
                          <div className="patient-medication-grid">
                            <label className="patient-form-field">
                              <span>{t("dose")} <small>{t("optional")}</small></span>
                              <input maxLength={60} value={medication.dose}
                                onChange={(event) => updateMedication(index, "dose", event.target.value)}
                                placeholder={t("doseHint")} />
                            </label>
                            <label className="patient-form-field">
                              <span>{t("frequency")} <small>{t("optional")}</small></span>
                              <input maxLength={60} value={medication.frequency}
                                onChange={(event) => updateMedication(index, "frequency", event.target.value)}
                                placeholder={t("frequencyHint")} />
                            </label>
                            <label className="patient-form-field">
                              <span>{t("duration")} <small>{t("optional")}</small></span>
                              <input maxLength={60} value={medication.duration}
                                onChange={(event) => updateMedication(index, "duration", event.target.value)}
                                placeholder={t("durationHint")} />
                            </label>
                          </div>
                          <label className="patient-form-field">
                            <span>{t("instructions")} <small>{t("optional")}</small></span>
                            <input maxLength={255} value={medication.instructions}
                              onChange={(event) => updateMedication(index, "instructions", event.target.value)}
                              placeholder={t("instructionsHint")} />
                          </label>
                        </fieldset>
                      ))}
                    </div>

                    <section className="patient-prescription-preview" aria-label={t("prescriptionPreview")}>
                      <div className="patient-prescription-preview-heading">
                        <span className="patient-prescription-preview-icon" aria-hidden="true">
                          <svg viewBox="0 0 24 24"><path d="M7 3h8l4 4v13a1 1 0 0 1-1 1H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2Z" /><path d="M14 3v5h5m-10 4h6m-6 4h6" /></svg>
                        </span>
                        <h4>{t("prescriptionPreview")}</h4>
                      </div>
                      {medications.some((item) => item.name.trim()) ? (
                        <ul>
                          {medications.filter((item) => item.name.trim()).map((item, index) => (
                            <li key={`${index}-${item.name}`}>
                              <strong>{item.name.trim()}</strong>
                              {(item.dose || item.frequency || item.duration) && (
                                <span>{[item.dose, item.frequency, item.duration].filter(Boolean).join(" · ")}</span>
                              )}
                              {item.instructions && <small>{item.instructions}</small>}
                            </li>
                          ))}
                        </ul>
                      ) : <p>{t("prescriptionPreviewEmpty")}</p>}
                      {prescriptionNotes.trim() && <p className="patient-prescription-preview-note">{prescriptionNotes}</p>}
                    </section>
                    </fieldset>

                    <footer className="patient-prescription-footer">
                      <p>{t("prescriptionPatientNote")}</p>
                      <button type="submit" className="btn patient-prescribe-submit" disabled={savingPrescription}>
                        {savingPrescription ? t("sendingPrescription") : t("sendPrescription")}
                      </button>
                    </footer>
                  </form>
                </section>
              )}
            </>
          )}
        </section>
      </div>
    </div>
  );
}
