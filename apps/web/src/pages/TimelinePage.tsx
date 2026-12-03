import { ChangeEvent, useEffect, useMemo, useRef, useState } from "react";
import { Link } from "react-router-dom";
import { useI18n } from "../i18n";
import { api, FamilyMember, TimelineEvent } from "../services/api";

const PAGE_SIZE = 50;

function eventLabel(type: string, t: ReturnType<typeof useI18n>["t"]) {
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

function EventIcon({ type }: { type: string }) {
  const common = { fill: "none", stroke: "currentColor", strokeWidth: 1.8, strokeLinecap: "round" as const, strokeLinejoin: "round" as const };
  let content;
  switch (type) {
    case "APPOINTMENT":
      content = <><rect x="4" y="6" width="16" height="15" rx="2" {...common} /><path d="M8 3v6m8-6v6M4 10h16" {...common} /><path d="m9 15 2 2 4-4" {...common} /></>;
      break;
    case "VISIT_SUMMARY":
      content = <><path d="M8 4H5v4a7 7 0 0 0 14 0V4h-3" {...common} /><path d="M8 4v4m8-4v4M12 15v2a4 4 0 0 0 8 0v-1" {...common} /><circle cx="20" cy="14" r="1" {...common} /></>;
      break;
    case "PRESCRIPTION":
      content = <><path d="M7 3h8l4 4v13a1 1 0 0 1-1 1H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2Z" {...common} /><path d="M14 3v5h5m-10 4h6m-6 4h6" {...common} /></>;
      break;
    case "VACCINATION":
      content = <><path d="m14 4 6 6M16 2l6 6M13 7l4 4M5 15l7-7 4 4-7 7H5v-4Z" {...common} /><path d="m3 21 4-4m-1-4-3 3m9-9 3 3" {...common} /></>;
      break;
    case "MEASUREMENT":
      content = <><path d="M20.8 8.8c0 5.2-8.8 11-8.8 11s-8.8-5.8-8.8-11A4.8 4.8 0 0 1 12 6.4a4.8 4.8 0 0 1 8.8 2.4Z" {...common} /><path d="M8 12h2l1-2 2 4 1-2h2" {...common} /></>;
      break;
    case "DOCUMENT":
      content = <><path d="M7 3h8l4 4v13a1 1 0 0 1-1 1H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2Z" {...common} /><path d="M14 3v5h5M9 13h6m-6 4h6" {...common} /></>;
      break;
    default:
      content = <><circle cx="12" cy="12" r="9" {...common} /><path d="M12 7v5l3 2" {...common} /></>;
  }
  return <svg viewBox="0 0 24 24" aria-hidden="true">{content}</svg>;
}

function detailsContent(event: TimelineEvent, t: ReturnType<typeof useI18n>["t"]) {
  if (!event.details) return null;
  if (event.type !== "VISIT_SUMMARY") return <p className="timeline-event-details">{event.details}</p>;

  const lines = event.details.split(/\r?\n/).filter(Boolean);
  return (
    <div className="timeline-summary">
      {lines.map((line, index) => {
        const match = line.match(/^(Checkup summary|Diagnosis|Treatment plan|Follow-up):\s*(.*)$/i);
        if (!match) return <p className="timeline-event-details" key={`${index}-${line}`}>{line}</p>;
        const key = match[1].toLowerCase();
        const label = key === "checkup summary" ? t("checkupSummary")
          : key === "treatment plan" ? t("treatmentPlan")
            : key === "follow-up" ? t("followUp") : t("diagnosis");
        if (key === "follow-up") {
          return (
            <div className="timeline-follow-up" key={`${index}-${line}`}>
              <span className="timeline-follow-up-icon" aria-hidden="true">
                <svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9" /><path d="M12 7v5l3 2" /></svg>
              </span>
              <span><strong>{label}</strong>{match[2] && <span>{match[2]}</span>}</span>
            </div>
          );
        }
        return (
          <p className={key === "checkup summary" ? "timeline-summary-main" : "timeline-summary-field"} key={`${index}-${line}`}>
            {key !== "checkup summary" && <strong>{label}: </strong>}{match[2]}
          </p>
        );
      })}
    </div>
  );
}

function filterEvents(events: TimelineEvent[], selectedMember: FamilyMember | undefined) {
  if (selectedMember?.relation === "SELF") {
    return events.filter((event) => event.memberId === null || event.memberId === selectedMember.id);
  }
  return events;
}

export default function TimelinePage() {
  const { t, lang } = useI18n();
  const [members, setMembers] = useState<FamilyMember[]>([]);
  const [familyLoading, setFamilyLoading] = useState(true);
  const [familyError, setFamilyError] = useState<string | null>(null);
  const [selectedMemberId, setSelectedMemberId] = useState("all");
  const [events, setEvents] = useState<TimelineEvent[]>([]);
  const [page, setPage] = useState(1);
  const [hasMore, setHasMore] = useState(false);
  const [loading, setLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [timelineError, setTimelineError] = useState<string | null>(null);
  const requestId = useRef(0);
  const selectedMemberRef = useRef("all");

  useEffect(() => {
    let active = true;
    api.family()
      .then((data) => { if (active) setMembers(data); })
      .catch((e: { message?: string }) => { if (active) setFamilyError(e.message ?? t("requestFailed")); })
      .finally(() => { if (active) setFamilyLoading(false); });
    return () => { active = false; };
  }, [t]);

  useEffect(() => {
    if (familyLoading) return;
    const request = ++requestId.current;
    selectedMemberRef.current = selectedMemberId;
    const selectedMember = members.find((member) => member.id === selectedMemberId);
    const filterId = selectedMemberId !== "all" && selectedMember?.relation !== "SELF" ? selectedMemberId : undefined;
    setLoading(true);
    setLoadingMore(false);
    setTimelineError(null);
    setEvents([]);
    setHasMore(false);
    setPage(1);
    api.timeline(0, filterId)
      .then((data) => {
        if (request !== requestId.current) return;
        setEvents(filterEvents(data, selectedMember));
        setHasMore(data.length === PAGE_SIZE);
      })
      .catch((e: { message?: string }) => {
        if (request === requestId.current) setTimelineError(e.message ?? t("requestFailed"));
      })
      .finally(() => { if (request === requestId.current) setLoading(false); });
    return () => {
      if (request === requestId.current) requestId.current += 1;
    };
  }, [selectedMemberId, members, familyLoading, t]);

  const memberById = useMemo(() => new Map(members.map((member) => [member.id, member])), [members]);
  const self = members.find((member) => member.relation === "SELF");
  const sortedEvents = useMemo(
    () => [...events].sort((a, b) => Date.parse(b.occurredAt) - Date.parse(a.occurredAt)),
    [events],
  );
  const groups = useMemo(() => {
    const result: { label: string; events: TimelineEvent[] }[] = [];
    for (const event of sortedEvents) {
      const label = new Intl.DateTimeFormat(lang, { month: "long", year: "numeric" }).format(new Date(event.occurredAt));
      const current = result[result.length - 1];
      if (current?.label === label) current.events.push(event);
      else result.push({ label, events: [event] });
    }
    return result;
  }, [sortedEvents, lang]);

  function changeMember(event: ChangeEvent<HTMLSelectElement>) {
    const nextMemberId = event.target.value;
    selectedMemberRef.current = nextMemberId;
    setSelectedMemberId(nextMemberId);
  }

  async function loadOlder() {
    if (loadingMore || !hasMore) return;
    const selectedId = selectedMemberId;
    const selectedMember = members.find((member) => member.id === selectedId);
    const filterId = selectedId !== "all" && selectedMember?.relation !== "SELF" ? selectedId : undefined;
    setLoadingMore(true);
    setTimelineError(null);
    try {
      const data = await api.timeline(page, filterId);
      if (selectedMemberRef.current !== selectedId) return;
      setEvents((current) => [...current, ...filterEvents(data, selectedMember)]);
      setPage((current) => current + 1);
      setHasMore(data.length === PAGE_SIZE);
    } catch (e) {
      if (selectedMemberRef.current === selectedId) setTimelineError((e as { message?: string }).message ?? t("requestFailed"));
    } finally {
      if (selectedMemberRef.current === selectedId) setLoadingMore(false);
    }
  }

  return (
    <div className="timeline-page">
      <header className="page-heading timeline-page-heading">
        <p className="page-eyebrow">{t("healthRecords")}</p>
        <h1>{t("timeline")}</h1>
        <p>{t("timelineIntro")}</p>
      </header>

      {familyError && <p className="error" role="alert">{familyError}</p>}
      {timelineError && <p className="error" role="alert">{timelineError}</p>}

      <section className="card timeline-panel" aria-label={t("timeline")}>
        <div className="timeline-toolbar">
          <label className="timeline-person-filter">
            <span>{t("viewRecordsFor")}</span>
            <select value={selectedMemberId} onChange={changeMember} disabled={familyLoading}>
              <option value="all">{t("allFamilyMembers")}</option>
              {members.map((member) => (
                <option key={member.id} value={member.id}>
                  {member.relation === "SELF" ? `${t("you")} · ${member.fullName}` : `${member.fullName} · ${member.relation === "SPOUSE" ? t("spouse") : member.relation === "CHILD" ? t("child") : member.relation === "PARENT" ? t("parent") : t("otherRelative")}`}
                </option>
              ))}
            </select>
          </label>
          <span className="timeline-event-count">{events.length} {t("events")}</span>
        </div>

        {loading ? (
          <p className="muted timeline-loading">{t("loading")}</p>
        ) : groups.length === 0 ? (
          <div className="timeline-empty">
            <span className="timeline-empty-icon"><EventIcon type="VISIT_SUMMARY" /></span>
            <h2>{t("timelineEmptyTitle")}</h2>
            <p className="muted">{t("timelineEmptyText")}</p>
            <Link to="/doctors" className="btn">{t("findNow")}</Link>
          </div>
        ) : (
          <>
            <div className="timeline-groups">
              {groups.map((group) => (
                <section className="timeline-month" key={group.label}>
                  <h2>{group.label}</h2>
                  <ol className="health-timeline">
                    {group.events.map((event) => {
                      const member = event.memberId ? memberById.get(event.memberId) : self;
                      const eventDate = new Date(event.occurredAt);
                      return (
                        <li className={`health-timeline-item timeline-type-${event.type.toLowerCase().replace(/_/g, "-")}`} key={event.id}>
                          <span className="health-timeline-marker"><EventIcon type={event.type} /></span>
                          <article className="health-timeline-card">
                            <div className="timeline-event-meta">
                              <span className="timeline-event-type">{eventLabel(event.type, t)}</span>
                              <time dateTime={event.occurredAt}>
                                {new Intl.DateTimeFormat(lang, { day: "numeric", month: "short", hour: "numeric", minute: "2-digit" }).format(eventDate)}
                              </time>
                            </div>
                            <h3>{event.title}</h3>
                            {selectedMemberId === "all" && member && (
                              <span className="timeline-member-tag">
                                <span aria-hidden="true">{member.fullName.trim().charAt(0).toUpperCase()}</span>
                                {member.fullName}
                              </span>
                            )}
                            {detailsContent(event, t)}
                          </article>
                        </li>
                      );
                    })}
                  </ol>
                </section>
              ))}
            </div>
            {hasMore && (
              <div className="timeline-load-more">
                <button className="btn btn-outline" type="button" onClick={loadOlder} disabled={loadingMore}>
                  {loadingMore ? t("loading") : t("loadOlderEvents")}
                </button>
              </div>
            )}
          </>
        )}
      </section>
    </div>
  );
}
