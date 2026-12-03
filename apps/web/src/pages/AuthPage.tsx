import { FormEvent, useState } from "react";
import { useNavigate } from "react-router-dom";
import { useI18n } from "../i18n";
import { api, ApiError, session } from "../services/api";

/** Sign in or create an account. */
export default function AuthPage() {
  const { t } = useI18n();
  const navigate = useNavigate();
  const [registering, setRegistering] = useState(false);
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);

  async function submit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    try {
      const tokens = registering ? await api.register(fullName, email, password) : await api.login(email, password);
      session.save(tokens);
      navigate("/");
    } catch (err) {
      setError((err as ApiError).message);
    }
  }

  return (
    <section className="auth-page">
      <aside className="auth-brand-panel">
        <div className="auth-brand-lockup">
          <img src="/salomat-mark.png" alt="" />
          <span>{t("brand")}</span>
        </div>
        <div className="auth-brand-copy">
          <p className="auth-brand-eyebrow">{t("authBrandEyebrow")}</p>
          <h2>{t("authBrandHeadline")}</h2>
          <p>{t("authBrandDescription")}</p>
          <div className="auth-brand-footnote">
            <span className="auth-footnote-mark" aria-hidden="true">+</span>
            <span>{t("authBrandFootnote")}</span>
          </div>
        </div>
        <div className="auth-brand-visual" aria-hidden="true">
          <span className="auth-orbit auth-orbit-one" />
          <span className="auth-orbit auth-orbit-two" />
          <span className="auth-visual-spark auth-spark-one" />
          <span className="auth-visual-spark auth-spark-two" />
          <div className="auth-visual-card">
            <img src="/salomat-mark.png" alt="" />
            <div className="auth-visual-lines"><span /><span /><span /></div>
            <span className="auth-visual-pulse" />
          </div>
        </div>
      </aside>
      <div className="auth-form-panel">
        <form onSubmit={submit} className="auth-card">
          <div className="auth-form-heading">
            <p className="auth-form-eyebrow">{t(registering ? "register" : "login")}</p>
            <h1>{registering ? t("register") : t("authWelcome")}</h1>
            <p>{t(registering ? "authRegisterIntro" : "authLoginIntro")}</p>
          </div>
          <div className="auth-mode-tabs" role="group" aria-label={t("login")}>
            <button type="button" className={!registering ? "active" : ""}
              aria-pressed={!registering} onClick={() => { setRegistering(false); setError(null); }}>
              {t("login")}
            </button>
            <button type="button" className={registering ? "active" : ""}
              aria-pressed={registering} onClick={() => { setRegistering(true); setError(null); }}>
              {t("register")}
            </button>
          </div>
          {registering && (
            <label className="auth-field">
              <span>{t("fullName")}</span>
              <input required autoComplete="name" maxLength={150} value={fullName}
                onChange={(e) => setFullName(e.target.value)} />
            </label>
          )}
          <label className="auth-field">
            <span>{t("email")}</span>
            <input required type="email" autoComplete="email" maxLength={255} value={email}
              onChange={(e) => setEmail(e.target.value)} />
          </label>
          <label className="auth-field">
            <span>{t("password")}</span>
            <input required type="password" autoComplete={registering ? "new-password" : "current-password"}
              minLength={registering ? 8 : undefined} maxLength={72} value={password}
              onChange={(e) => setPassword(e.target.value)} />
          </label>
          {error && <span className="error" role="alert">{error}</span>}
          <button className="btn auth-submit" type="submit">{registering ? t("register") : t("login")}</button>
          <p className="auth-privacy-note">{t("authPrivacyNote")}</p>
        </form>
      </div>
    </section>
  );
}
