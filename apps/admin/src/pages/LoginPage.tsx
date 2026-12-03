import { FormEvent, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import AuthShell from "../components/AuthShell";
import { useI18n } from "../i18n";
import { api, ApiError, session } from "../services/api";

export default function LoginPage() {
  const { t } = useI18n();
  const navigate = useNavigate();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);

  async function submit(e: FormEvent) {
    e.preventDefault();
    try {
      const tokens = await api.login(email, password);
      if (tokens.role === "PATIENT" || tokens.role === "PARENT") {
        setError("This panel is for doctors and administrators. Patients please use the Salomat website or app.");
        return;
      }
      session.save(tokens);
      navigate("/");
    } catch (err) {
      setError((err as ApiError).message);
    }
  }

  return (
    <AuthShell>
      <form onSubmit={submit} className="auth-card auth-card-compact">
        <div className="auth-form-heading">
          <p className="auth-form-eyebrow">{t("authDoctorStaff")}</p>
          <h1>{t("authWelcome")}</h1>
          <p>{t("authLoginIntro")}</p>
        </div>
        <label className="auth-field">
          <span>{t("email")}</span>
          <input required type="email" autoComplete="email" value={email}
            onChange={(e) => setEmail(e.target.value)} />
        </label>
        <label className="auth-field">
          <span>{t("password")}</span>
          <input required type="password" autoComplete="current-password" value={password}
            onChange={(e) => setPassword(e.target.value)} />
        </label>
        {error && <span className="error" role="alert">{error}</span>}
        <button className="btn" type="submit">{t("login")}</button>
        <p className="auth-alternate"><Link to="/doctor-signup">{t("doctorRegisterLink")}</Link></p>
      </form>
    </AuthShell>
  );
}
