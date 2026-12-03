import { FormEvent, useState } from "react";
import { Link, useNavigate, useSearchParams } from "react-router-dom";
import AuthShell from "../components/AuthShell";
import { useI18n } from "../i18n";
import { api, session } from "../services/api";

function messageOf(error: unknown, fallback: string): string {
  return typeof error === "object" && error !== null && "message" in error
    && typeof error.message === "string" ? error.message : fallback;
}

export default function DoctorInvitationPage() {
  const { t } = useI18n();
  const navigate = useNavigate();
  const [searchParams] = useSearchParams();
  const token = searchParams.get("token") ?? "";
  const [password, setPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(token ? null : t("doctorInviteInvalid"));

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    if (password !== confirmPassword) {
      setError(t("passwordMismatch"));
      return;
    }
    if (!token) {
      setError(t("doctorInviteInvalid"));
      return;
    }

    setSaving(true);
    try {
      const tokens = await api.acceptDoctorInvitation(token, password);
      session.save(tokens);
      navigate("/", { replace: true });
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    } finally {
      setSaving(false);
    }
  }

  return (
    <AuthShell>
      <form className="auth-card auth-card-compact" onSubmit={submit}>
        <div className="auth-form-heading">
          <p className="auth-form-eyebrow">{t("authDoctorStaff")}</p>
          <h1>{t("doctorInviteTitle")}</h1>
          <p>{t("doctorInviteIntro")}</p>
        </div>
        <label className="directory-field">
          <span>{t("newPassword")}</span>
          <input required type="password" minLength={8} maxLength={72} autoComplete="new-password" value={password}
            onChange={(event) => setPassword(event.target.value)} />
        </label>
        <label className="directory-field">
          <span>{t("confirmPassword")}</span>
          <input required type="password" minLength={8} maxLength={72} autoComplete="new-password" value={confirmPassword}
            onChange={(event) => setConfirmPassword(event.target.value)} />
        </label>
        {error && <p className="directory-message error" role="alert">{error}</p>}
        <button className="btn" type="submit" disabled={saving || !token}>
          {saving ? t("saving") : t("acceptInvitation")}
        </button>
        <Link to="/login">{t("backToLogin")}</Link>
      </form>
    </AuthShell>
  );
}
