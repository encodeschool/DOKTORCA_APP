import { FormEvent, useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import { useI18n } from "../i18n";
import { api, ApiError, session, Tokens } from "../services/api";

function formatPhoneInput(value: string): string {
  const compact = value.replace(/[\s().-]/g, "");
  if (compact.startsWith("+")) return compact;
  if (compact.startsWith("00")) return `+${compact.slice(2)}`;
  return compact;
}

/** Sign in or create an account. */
export default function AuthPage() {
  const { t } = useI18n();
  const navigate = useNavigate();
  const [registering, setRegistering] = useState(false);
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [phoneNumber, setPhoneNumber] = useState("");
  const [challengeId, setChallengeId] = useState<string | null>(null);
  const [verificationCode, setVerificationCode] = useState("");
  const [resendSeconds, setResendSeconds] = useState(0);
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (resendSeconds === 0) return;
    const timer = window.setTimeout(
      () => setResendSeconds((seconds) => Math.max(0, seconds - 1)),
      1000,
    );
    return () => window.clearTimeout(timer);
  }, [resendSeconds]);

  function resetVerification() {
    setChallengeId(null);
    setVerificationCode("");
    setResendSeconds(0);
    setInfo(null);
  }

  async function requestCode() {
    setError(null);
    setInfo(null);
    setBusy(true);
    try {
      const challenge = await api.requestRegistrationCode(email, phoneNumber, "PATIENT");
      setChallengeId(challenge.challengeId);
      setVerificationCode("");
      setResendSeconds(60);
      setInfo(t("verificationCodeSent"));
    } catch (err) {
      setError((err as ApiError).message);
    } finally {
      setBusy(false);
    }
  }

  async function submit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setInfo(null);
    if (registering && !challengeId) {
      await requestCode();
      return;
    }
    setBusy(true);
    try {
      let tokens: Tokens;
      if (registering) {
        const ticket = await api.verifyRegistrationCode(challengeId!, verificationCode);
        tokens = await api.register(
          fullName, email, password, phoneNumber, ticket.verificationToken,
        );
      } else {
        tokens = await api.login(email, password);
      }
      session.save(tokens);
      navigate("/");
    } catch (err) {
      setError((err as ApiError).message);
    } finally {
      setBusy(false);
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
              aria-pressed={!registering} onClick={() => { setRegistering(false); setError(null); resetVerification(); }}>
              {t("login")}
            </button>
            <button type="button" className={registering ? "active" : ""}
              aria-pressed={registering} onClick={() => { setRegistering(true); setError(null); resetVerification(); }}>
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
              onChange={(e) => { setEmail(e.target.value); resetVerification(); }} />
          </label>
          <label className="auth-field">
            <span>{t("password")}</span>
            <input required type="password" autoComplete={registering ? "new-password" : "current-password"}
              minLength={registering ? 8 : undefined} maxLength={72} value={password}
              onChange={(e) => setPassword(e.target.value)} />
          </label>
          {registering && (
            <>
              <label className="auth-field">
                <span>{t("phoneNumber")}</span>
                <input required type="tel" autoComplete="tel" maxLength={32}
                  pattern="[+]?[1-9][0-9]{7,14}" placeholder="+998901234567"
                  value={phoneNumber} onChange={(e) => {
                    setPhoneNumber(formatPhoneInput(e.target.value));
                    resetVerification();
                  }} />
              </label>
              {challengeId && (
                <label className="auth-field">
                  <span>{t("verificationCode")}</span>
                  <input required inputMode="numeric" autoComplete="one-time-code"
                    maxLength={6} pattern="[0-9]{6}" value={verificationCode}
                    onChange={(e) => setVerificationCode(e.target.value)} />
                </label>
              )}
              {challengeId && (
                <button className="auth-resend-code" type="button"
                  disabled={busy || resendSeconds > 0}
                  onClick={() => void requestCode()}>
                  {resendSeconds > 0
                    ? `${t("resendVerificationCode")} (${resendSeconds}s)`
                    : t("resendVerificationCode")}
                </button>
              )}
            </>
          )}
          {error && <span className="error" role="alert">{error}</span>}
          {info && <span className="auth-info" role="status">{info}</span>}
          <button className="btn auth-submit" type="submit" disabled={busy}>
            {busy ? t("saving") : registering
              ? challengeId ? t("verifyCreateAccount") : t("sendVerificationCode")
              : t("login")}
          </button>
          <p className="auth-privacy-note">{t("authPrivacyNote")}</p>
        </form>
      </div>
    </section>
  );
}
