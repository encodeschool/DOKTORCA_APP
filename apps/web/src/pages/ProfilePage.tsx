import { FormEvent, useEffect, useState } from "react";
import { useI18n } from "../i18n";
import { api, UserProfile } from "../services/api";

function errorText(error: unknown, fallback: string): string {
  if (typeof error === "object" && error !== null && "message" in error && typeof error.message === "string") {
    return error.message;
  }
  return fallback;
}

export default function ProfilePage() {
  const { t } = useI18n();
  const [profile, setProfile] = useState<UserProfile | null>(null);
  const [fullName, setFullName] = useState("");
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [saved, setSaved] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [currentPassword, setCurrentPassword] = useState("");
  const [newPassword, setNewPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [changingPassword, setChangingPassword] = useState(false);
  const [passwordSaved, setPasswordSaved] = useState(false);
  const [passwordError, setPasswordError] = useState<string | null>(null);
  const [reloadKey, setReloadKey] = useState(0);

  useEffect(() => {
    let active = true;
    setLoading(true);
    setError(null);
    api.me()
      .then((me) => {
        if (active) {
          setProfile(me);
          setFullName(me.fullName);
        }
      })
      .catch((requestError: unknown) => {
        if (active) setError(errorText(requestError, t("profileLoadFailed")));
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => { active = false; };
  }, [reloadKey, t]);

  async function saveProfile(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const updatedName = fullName.trim();
    if (!profile || !updatedName) return;
    setSaving(true);
    setSaved(false);
    setError(null);
    try {
      const updated = await api.updateMe({ fullName: updatedName });
      setProfile(updated);
      setFullName(updated.fullName);
      setSaved(true);
    } catch (requestError: unknown) {
      setError(errorText(requestError, t("profileUpdateFailed")));
    } finally {
      setSaving(false);
    }
  }

  async function changePassword(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (newPassword !== confirmPassword) {
      setPasswordSaved(false);
      setPasswordError(t("passwordsDoNotMatch"));
      return;
    }
    setChangingPassword(true);
    setPasswordSaved(false);
    setPasswordError(null);
    try {
      await api.changePassword({ currentPassword, newPassword });
      setCurrentPassword("");
      setNewPassword("");
      setConfirmPassword("");
      setPasswordSaved(true);
    } catch (requestError: unknown) {
      setPasswordError(errorText(requestError, t("passwordChangeFailed")));
    } finally {
      setChangingPassword(false);
    }
  }

  return (
    <section className="profile-page">
      <header className="page-heading">
        <h1>{t("profile")}</h1>
        <p>{t("profileIntro")}</p>
      </header>
      {loading && <p className="muted" role="status">{t("loading")}</p>}
      {!loading && !profile && (
        <div className="card profile-card">
          <p className="error" role="alert">{error ?? t("profileLoadFailed")}</p>
          <button type="button" className="btn" onClick={() => setReloadKey((key) => key + 1)}>{t("retry")}</button>
        </div>
      )}
      {!loading && profile && (
        <>
          <form className="card profile-card" onSubmit={saveProfile}>
            <div className="profile-card-heading">
              <span className="profile-avatar" aria-hidden="true">{profile.fullName.trim().charAt(0).toUpperCase()}</span>
              <div>
                <h2>{t("personalInformation")}</h2>
                <p>{t("profileDetails")}</p>
              </div>
            </div>
            <div className="profile-fields">
              <label className="profile-field">
                <span>{t("fullName")}</span>
                <input
                  autoComplete="name"
                  maxLength={150}
                  required
                  value={fullName}
                  onChange={(event) => { setFullName(event.target.value); setSaved(false); }}
                />
              </label>
              <label className="profile-field">
                <span>{t("email")}</span>
                <input value={profile.email} readOnly />
              </label>
              <label className="profile-field">
                <span>{t("phoneNumber")}</span>
                <input value={profile.phoneNumber || t("notProvided")} readOnly />
              </label>
            </div>
            <p className="profile-note muted">{t("profileReadOnlyNote")}</p>
            {error && <p className="error" role="alert">{error}</p>}
            {saved && <p className="profile-saved" role="status">{t("changesSaved")}</p>}
            <div className="profile-actions">
              <button type="submit" className="btn" disabled={saving || !fullName.trim() || fullName.trim() === profile.fullName}>
                {saving ? t("saving") : t("saveChanges")}
              </button>
            </div>
          </form>
          <form className="card profile-card profile-password-card" onSubmit={changePassword}>
            <div className="profile-card-heading">
              <div>
                <h2>{t("changePassword")}</h2>
                <p>{t("passwordChangeIntro")}</p>
              </div>
            </div>
            <div className="profile-fields">
              <label className="profile-field">
                <span>{t("currentPassword")}</span>
                <input
                  type="password"
                  autoComplete="current-password"
                  maxLength={72}
                  required
                  value={currentPassword}
                  onChange={(event) => { setCurrentPassword(event.target.value); setPasswordSaved(false); setPasswordError(null); }}
                />
              </label>
              <label className="profile-field">
                <span>{t("newPassword")}</span>
                <input
                  type="password"
                  autoComplete="new-password"
                  minLength={8}
                  maxLength={72}
                  required
                  value={newPassword}
                  onChange={(event) => { setNewPassword(event.target.value); setPasswordSaved(false); setPasswordError(null); }}
                />
              </label>
              <label className="profile-field">
                <span>{t("confirmNewPassword")}</span>
                <input
                  type="password"
                  autoComplete="new-password"
                  minLength={8}
                  maxLength={72}
                  required
                  value={confirmPassword}
                  onChange={(event) => { setConfirmPassword(event.target.value); setPasswordSaved(false); setPasswordError(null); }}
                />
              </label>
            </div>
            <p className="profile-note muted">{t("passwordLengthHint")}</p>
            {passwordError && <p className="error" role="alert">{passwordError}</p>}
            {passwordSaved && <p className="profile-saved" role="status">{t("passwordChanged")}</p>}
            <div className="profile-actions">
              <button type="submit" className="btn" disabled={changingPassword}>
                {changingPassword ? t("changingPassword") : t("changePassword")}
              </button>
            </div>
          </form>
        </>
      )}
    </section>
  );
}
