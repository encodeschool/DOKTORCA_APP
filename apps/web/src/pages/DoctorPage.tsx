import { useEffect, useState } from "react";
import { useNavigate, useParams } from "react-router-dom";
import { useI18n } from "../i18n";
import { api, DoctorProfile, FamilyMember, Review, session } from "../services/api";

function isoDay(offset: number): string {
  const d = new Date();
  d.setDate(d.getDate() + offset);
  return d.toISOString().substring(0, 10);
}

/** Doctor profile, reviews, free time slots and booking. */
export default function DoctorPage() {
  const { t } = useI18n();
  const navigate = useNavigate();
  const id = Number(useParams().id);
  const [doctor, setDoctor] = useState<DoctorProfile | null>(null);
  const [reviews, setReviews] = useState<Review[]>([]);
  const [day, setDay] = useState(isoDay(0));
  const [slots, setSlots] = useState<string[]>([]);
  const [type, setType] = useState("IN_PERSON");
  const [familyMembers, setFamilyMembers] = useState<FamilyMember[]>([]);
  const [selectedMemberId, setSelectedMemberId] = useState("");
  const [familyLoading, setFamilyLoading] = useState(session.isLoggedIn);
  const [familyError, setFamilyError] = useState<string | null>(null);
  const [familyRetry, setFamilyRetry] = useState(0);
  const [busySlot, setBusySlot] = useState<string | null>(null);
  const [message, setMessage] = useState<string | null>(null);

  useEffect(() => {
    api.doctor(id).then(setDoctor).catch((e: { message: string }) => setMessage(e.message));
    api.reviews(id).then(setReviews).catch(() => setReviews([]));
  }, [id]);

  useEffect(() => {
    if (!session.isLoggedIn()) {
      setFamilyLoading(false);
      return;
    }
    let active = true;
    setFamilyLoading(true);
    setFamilyError(null);
    api.family()
      .then((members) => {
        if (!active) return;
        setFamilyMembers(members);
        setSelectedMemberId(members.find((member) => member.relation === "SELF")?.id ?? "");
      })
      .catch((error: { message?: string }) => {
        if (active) setFamilyError(error.message ?? t("requestFailed"));
      })
      .finally(() => { if (active) setFamilyLoading(false); });
    return () => { active = false; };
  }, [familyRetry, t]);

  useEffect(() => {
    api.slots(id, day).then(setSlots).catch(() => setSlots([]));
  }, [id, day]);

  async function book(startsAt: string) {
    if (!session.isLoggedIn()) { setMessage(t("needLogin")); navigate("/login"); return; }
    if (familyLoading || familyError || busySlot) return;
    setBusySlot(startsAt);
    setMessage(null);
    try {
      await api.book(id, startsAt, type, selectedMemberId || undefined);
      navigate("/appointments");
    } catch (e) {
      setMessage((e as { message?: string }).message ?? t("requestFailed"));
      api.slots(id, day).then(setSlots).catch(() => setSlots([]));
    } finally {
      setBusySlot(null);
    }
  }

  function relationLabel(member: FamilyMember) {
    switch (member.relation) {
      case "SELF": return `${t("myself")} · ${member.fullName}`;
      case "SPOUSE": return `${member.fullName} · ${t("spouse")}`;
      case "CHILD": return `${member.fullName} · ${t("child")}`;
      case "PARENT": return `${member.fullName} · ${t("parent")}`;
      default: return `${member.fullName} · ${t("otherRelative")}`;
    }
  }

  async function share() {
    if (!session.isLoggedIn()) { navigate("/login"); return; }
    try { await api.share(id); setMessage(t("shared")); }
    catch (e) { setMessage((e as { message: string }).message); }
  }

  if (!doctor) return <p>{message ?? t("loading")}</p>;
  return (
    <>
      <div className="card">
        <h1 style={{ marginTop: 0 }}>{doctor.fullName}</h1>
        <p>{doctor.specialization} · {doctor.clinicName}{doctor.address ? ` · ${doctor.address}` : ""}</p>
        <p>⭐ {doctor.rating} ({doctor.reviewsCount}) · {doctor.experienceYears} y · {doctor.languages ?? ""}</p>
        <strong>{doctor.consultationPrice.toLocaleString()} UZS</strong>
      </div>
      {message && <p role="status">{message}</p>}
      <h2>{t("chooseDate")}</h2>
      <div className="row">
        {[0, 1, 2, 3, 4, 5, 6].map((o) => (
          <button key={o} className={`chip ${day === isoDay(o) ? "on" : ""}`} onClick={() => setDay(isoDay(o))}>{isoDay(o).substring(5)}</button>
        ))}
      </div>
      <div className="row" style={{ margin: "var(--space-3) 0" }}>
        <button className={`chip ${type === "IN_PERSON" ? "on" : ""}`} onClick={() => setType("IN_PERSON")}>{t("inPerson")}</button>
        {doctor.onlineAvailable && <button className={`chip ${type === "ONLINE" ? "on" : ""}`} onClick={() => setType("ONLINE")}>{t("online")}</button>}
      </div>
      {session.isLoggedIn() && (
        <section className="booking-person-panel" aria-label={t("bookingFor")}>
          <div className="booking-person-copy">
            <span className="booking-person-icon" aria-hidden="true">
              <svg viewBox="0 0 24 24"><circle cx="9" cy="8" r="3.5" /><path d="M2.8 20a6.2 6.2 0 0 1 12.4 0m3-8v6m-3-3h6" /></svg>
            </span>
            <div>
              <strong>{t("bookingFor")}</strong>
              <p>{t("bookingForHint")}</p>
            </div>
          </div>
          {familyLoading ? (
            <p className="booking-family-status" role="status">{t("loadingFamilyMembers")}</p>
          ) : familyError ? (
            <div className="booking-family-error" role="alert">
              <span>{t("familyMembersLoadError")}: {familyError}</span>
              <button type="button" onClick={() => setFamilyRetry((retry) => retry + 1)}>{t("retry")}</button>
            </div>
          ) : (
            <label className="booking-person-select">
              <span className="visually-hidden">{t("bookingFor")}</span>
              <select value={selectedMemberId} onChange={(event) => {
                setSelectedMemberId(event.target.value);
                setMessage(null);
              }} disabled={busySlot !== null}>
                {!familyMembers.some((member) => member.relation === "SELF") && (
                  <option value="">{t("myself")}</option>
                )}
                {familyMembers.filter((member) => member.relation === "SELF")
                  .map((member) => <option key={member.id} value={member.id}>{relationLabel(member)}</option>)}
                {familyMembers.filter((member) => member.relation !== "SELF")
                  .map((member) => <option key={member.id} value={member.id}>{relationLabel(member)}</option>)}
              </select>
              <svg viewBox="0 0 20 20" aria-hidden="true"><path d="m5 7 5 5 5-5" /></svg>
            </label>
          )}
        </section>
      )}
      {message && <p className="booking-message" role="alert">{message}</p>}
      <h2>{t("chooseTime")}</h2>
      {slots.length === 0 && <p className="muted">{t("noSlots")}</p>}
      <div className="row">
        {slots.map((s) => (
          <button key={s} className="chip" onClick={() => book(s)}
            disabled={busySlot !== null || (session.isLoggedIn() && (familyLoading || familyError !== null))}>
            {busySlot === s ? t("booking") : new Date(s).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}
          </button>
        ))}
      </div>
      <p><button className="btn secondary" onClick={share}>{t("shareRecords")}</button></p>
      <h2>{t("reviews")}</h2>
      {reviews.length === 0 && <p className="muted">{t("noData")}</p>}
      {reviews.map((r) => <div key={r.id} className="card" style={{ marginBottom: 8 }}>{"★".repeat(r.rating)} {r.comment}</div>)}
    </>
  );
}
