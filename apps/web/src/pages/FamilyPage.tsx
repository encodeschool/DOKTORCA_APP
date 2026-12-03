import { FormEvent, useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { useI18n } from "../i18n";
import { api, FamilyMember } from "../services/api";

const RELATIONS = ["SPOUSE", "CHILD", "PARENT", "OTHER"] as const;

function relationLabel(relation: string, t: ReturnType<typeof useI18n>["t"]) {
  switch (relation) {
    case "SELF": return t("you");
    case "SPOUSE": return t("spouse");
    case "CHILD": return t("child");
    case "PARENT": return t("parent");
    default: return t("otherRelative");
  }
}

function PersonNode({ member, isSelf = false }: { member: FamilyMember; isSelf?: boolean }) {
  const { t } = useI18n();
  const initials = member.fullName.trim().split(/\s+/).slice(0, 2).map((part) => part[0]).join("").toUpperCase();

  return (
    <article className={`family-tree-person${isSelf ? " family-tree-person-self" : ""}`}>
      <span className="family-tree-avatar" aria-hidden="true">{initials || "?"}</span>
      <span className="family-tree-person-name">{member.fullName}</span>
      <span className="family-tree-person-relation">{relationLabel(member.relation, t)}</span>
    </article>
  );
}

export default function FamilyPage() {
  const { t } = useI18n();
  const [members, setMembers] = useState<FamilyMember[]>([]);
  const [name, setName] = useState("");
  const [relation, setRelation] = useState<(typeof RELATIONS)[number]>("CHILD");
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    let active = true;
    api.family()
      .then((data) => { if (active) setMembers(data); })
      .catch((e: { message?: string }) => { if (active) setError(e.message ?? t("requestFailed")); })
      .finally(() => { if (active) setLoading(false); });
    return () => { active = false; };
  }, [t]);

  async function add(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const fullName = name.trim();
    if (!fullName || saving) return;

    setSaving(true);
    setError(null);
    try {
      const member = await api.addMember(fullName, relation);
      setMembers((current) => [...current, member]);
      setName("");
    } catch (e) {
      setError((e as { message?: string }).message ?? t("requestFailed"));
    } finally {
      setSaving(false);
    }
  }

  const self = members.find((member) => member.relation === "SELF");
  const parents = members.filter((member) => member.relation === "PARENT");
  const spouses = members.filter((member) => member.relation === "SPOUSE");
  const children = members.filter((member) => member.relation === "CHILD");
  const extended = members.filter((member) => member.relation === "OTHER");

  return (
    <div className="family-page">
      <header className="page-heading">
        <p className="page-eyebrow">{t("family")}</p>
        <h1>{t("family")}</h1>
        <p>{t("familyIntro")}</p>
      </header>

      {error && <p className="error family-error" role="alert">{error}</p>}

      <div className="family-page-layout">
        <section className="card family-tree-panel" aria-labelledby="family-tree-title">
          <div className="family-panel-heading">
            <div>
              <h2 id="family-tree-title">{t("familyTree")}</h2>
              <p className="muted">{t("familyTreeIntro")}</p>
            </div>
            <span className="family-member-count">{members.length} {t("members")}</span>
          </div>

          {loading ? (
            <p className="muted family-loading">{t("loading")}</p>
          ) : members.length === 0 ? (
            <div className="family-empty">
              <span className="family-empty-icon" aria-hidden="true">
                <svg viewBox="0 0 32 32"><circle cx="16" cy="9" r="4" /><circle cx="7" cy="23" r="3" /><circle cx="25" cy="23" r="3" /><path d="M16 13v5M7 20v-2h18v2" /></svg>
              </span>
              <strong>{t("familyEmptyTitle")}</strong>
              <p className="muted">{t("familyEmptyText")}</p>
            </div>
          ) : (
            <div className="family-tree-viewport">
              <div className="family-tree-diagram" aria-label={t("familyTree")}>
                {parents.length > 0 && (
                  <div className={`family-tree-parents${parents.length === 1 ? " single" : ""}`} aria-label={t("parent")}>
                    {parents.map((member) => <PersonNode key={member.id} member={member} />)}
                  </div>
                )}

                <div className={`family-tree-root${parents.length ? " has-parents" : ""}${spouses.length ? " has-spouses" : ""}${children.length ? " has-children" : ""}`}>
                  {self && <PersonNode member={self} isSelf />}
                  {!self && (
                    <article className="family-tree-person family-tree-person-self">
                      <span className="family-tree-avatar" aria-hidden="true">?</span>
                      <span className="family-tree-person-name">{t("you")}</span>
                      <span className="family-tree-person-relation">{t("profileOwner")}</span>
                    </article>
                  )}
                  {spouses.map((member) => <PersonNode key={member.id} member={member} />)}
                </div>

                {children.length > 0 && (
                  <div className={`family-tree-children${children.length === 1 ? " single" : ""}`} aria-label={t("child")}>
                    {children.map((member) => <PersonNode key={member.id} member={member} />)}
                  </div>
                )}
              </div>
            </div>
          )}

          {extended.length > 0 && (
            <div className="family-extended">
              <h3>{t("extendedFamily")}</h3>
              <div className="family-extended-list">
                {extended.map((member) => <PersonNode key={member.id} member={member} />)}
              </div>
            </div>
          )}
        </section>

        <aside className="card family-add-panel">
          <span className="family-add-icon" aria-hidden="true">+</span>
          <h2>{t("addFamilyMember")}</h2>
          <p className="muted">{t("addFamilyMemberIntro")}</p>
          <form onSubmit={add} className="family-add-form">
            <label>
              <span>{t("name")}</span>
              <input
                required
                maxLength={150}
                value={name}
                onChange={(event) => setName(event.target.value)}
                placeholder={t("familyMemberNamePlaceholder")}
              />
            </label>
            <label>
              <span>{t("relation")}</span>
              <select value={relation} onChange={(event) => setRelation(event.target.value as (typeof RELATIONS)[number])}>
                {RELATIONS.map((item) => <option key={item} value={item}>{relationLabel(item, t)}</option>)}
              </select>
            </label>
            <button className="btn family-add-submit" type="submit" disabled={saving}>
              {saving ? t("saving") : t("addFamilyMember")}
            </button>
          </form>
          <Link className="family-timeline-link" to="/timeline">{t("viewTimeline")}</Link>
        </aside>
      </div>
    </div>
  );
}
