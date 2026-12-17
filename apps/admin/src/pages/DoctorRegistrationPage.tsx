import { FormEvent, useEffect, useState } from "react";
import { Link } from "react-router-dom";
import AuthShell from "../components/AuthShell";
import { useI18n } from "../i18n";
import LocationPicker from "../components/LocationPicker";
import { api, DoctorRegistrationRequest } from "../services/api";

function formatPhoneInput(value: string): string {
  const compact = value.replace(/[\s().-]/g, "");
  if (compact.startsWith("+")) return compact;
  if (compact.startsWith("00")) return `+${compact.slice(2)}`;
  return compact;
}

const INITIAL_FORM: DoctorRegistrationRequest = {
  fullName: "",
  email: "",
  password: "",
  phoneNumber: "",
  verificationToken: "",
  specialization: "",
  clinicName: "",
  address: "",
  city: "",
  latitude: 41.3111,
  longitude: 69.2797,
  experienceYears: 0,
  consultationPrice: 0,
  languages: "",
  onlineAvailable: false,
};

function messageOf(error: unknown, fallback: string): string {
  return typeof error === "object" && error !== null && "message" in error
    && typeof error.message === "string" ? error.message : fallback;
}

export default function DoctorRegistrationPage() {
  const { t } = useI18n();
  const [form, setForm] = useState(INITIAL_FORM);
  const [confirmPassword, setConfirmPassword] = useState("");
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [submitted, setSubmitted] = useState(false);
  const [challengeId, setChallengeId] = useState<string | null>(null);
  const [verificationCode, setVerificationCode] = useState("");
  const [resendSeconds, setResendSeconds] = useState(0);
  const [verificationInfo, setVerificationInfo] = useState<string | null>(null);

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
    setVerificationInfo(null);
  }

  async function requestCode() {
    setError(null);
    setVerificationInfo(null);
    setSaving(true);
    try {
      const challenge = await api.requestDoctorRegistrationCode(
        form.email,
        form.phoneNumber,
      );
      setChallengeId(challenge.challengeId);
      setVerificationCode("");
      setResendSeconds(60);
      setVerificationInfo(t("verificationCodeSent"));
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    } finally {
      setSaving(false);
    }
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    if (form.password !== confirmPassword) {
      setError(t("passwordMismatch"));
      return;
    }
    if (!challengeId || !verificationCode) {
      setError(t("verifyPhoneBeforeSubmit"));
      return;
    }

    setSaving(true);
    try {
      const ticket = await api.verifyRegistrationCode(
        challengeId,
        verificationCode,
      );
      await api.registerDoctor({
        ...form,
        latitude: Number(form.latitude),
        longitude: Number(form.longitude),
        email: form.email.trim(),
        phoneNumber: form.phoneNumber.trim(),
        verificationToken: ticket.verificationToken,
      });
      setSubmitted(true);
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    } finally {
      setSaving(false);
    }
  }

  if (submitted) {
    return (
      <AuthShell>
        <section className="auth-card auth-card-compact onboarding-success" role="status">
          <h1>{t("applicationSubmitted")}</h1>
          <p>{t("applicationSubmittedIntro")}</p>
          <Link className="btn" to="/login">{t("backToLogin")}</Link>
        </section>
      </AuthShell>
    );
  }

  return (
    <AuthShell className="auth-shell-long">
      <section className="auth-card auth-card-wide">
        <div className="auth-form-heading">
          <p className="auth-form-eyebrow">{t("authDoctorStaff")}</p>
          <h1>{t("doctorRegisterTitle")}</h1>
          <p>{t("doctorRegisterIntro")}</p>
        </div>
        <form className="directory-fields onboarding-fields" onSubmit={submit}>
          <label className="directory-field">
            <span>{t("fullName")}</span>
            <input required maxLength={150} autoComplete="name" value={form.fullName}
              onChange={(event) => setForm({ ...form, fullName: event.target.value })} />
          </label>
          <label className="directory-field">
            <span>{t("email")}</span>
            <input required type="email" maxLength={255} autoComplete="email" value={form.email}
              onChange={(event) => {
                setForm({ ...form, email: event.target.value });
                resetVerification();
              }} />
          </label>
          <label className="directory-field">
            <span>{t("password")}</span>
            <input required type="password" minLength={8} maxLength={72} autoComplete="new-password" value={form.password}
              onChange={(event) => setForm({ ...form, password: event.target.value })} />
          </label>
          <label className="directory-field">
            <span>{t("confirmPassword")}</span>
            <input required type="password" minLength={8} maxLength={72} autoComplete="new-password" value={confirmPassword}
              onChange={(event) => setConfirmPassword(event.target.value)} />
          </label>
          <label className="directory-field">
            <span>{t("phoneNumber")}</span>
            <input required type="tel" maxLength={32} autoComplete="tel"
              pattern="[+]?[1-9][0-9]{7,14}" placeholder="+998901234567"
              value={form.phoneNumber}
              onChange={(event) => {
                setForm({ ...form, phoneNumber: formatPhoneInput(event.target.value) });
                resetVerification();
              }} />
          </label>
          <div className="directory-field">
            <span>{t("verificationCode")}</span>
            <div className="directory-inline-actions">
              <button type="button" className="verification-send"
                disabled={saving || resendSeconds > 0}
                onClick={() => void requestCode()}>
                {challengeId
                  ? resendSeconds > 0
                    ? `${t("resendVerificationCode")} (${resendSeconds}s)`
                    : t("resendVerificationCode")
                  : t("sendVerificationCode")}
              </button>
              {challengeId && (
                <input required inputMode="numeric" autoComplete="one-time-code"
                  maxLength={6} pattern="[0-9]{6}" value={verificationCode}
                  onChange={(event) => setVerificationCode(event.target.value)} />
              )}
            </div>
            {verificationInfo && <small role="status">{verificationInfo}</small>}
          </div>
          <label className="directory-field">
            <span>{t("specialization")}</span>
            <input required maxLength={80} value={form.specialization}
              onChange={(event) => setForm({ ...form, specialization: event.target.value })} />
          </label>
          <label className="directory-field">
            <span>{t("clinicName")}</span>
            <input required maxLength={150} value={form.clinicName}
              onChange={(event) => setForm({ ...form, clinicName: event.target.value })} />
          </label>
          <label className="directory-field">
            <span>{t("address")}</span>
            <input maxLength={255} value={form.address}
              onChange={(event) => setForm({ ...form, address: event.target.value })} />
          </label>
          <label className="directory-field">
            <span>{t("city")}</span>
            <input maxLength={80} value={form.city}
              onChange={(event) => setForm({ ...form, city: event.target.value })} />
          </label>
          <label className="directory-field">
            <span>{t("experienceYears")}</span>
            <input required type="number" min="0" max="100" step="1" value={form.experienceYears}
              onChange={(event) => setForm({ ...form, experienceYears: Number(event.target.value) })} />
          </label>
          <label className="directory-field">
            <span>{t("consultationPrice")}</span>
            <input required type="number" min="0" step="0.01" value={form.consultationPrice}
              onChange={(event) => setForm({ ...form, consultationPrice: Number(event.target.value) })} />
          </label>
          <label className="directory-field">
            <span>{t("languages")}</span>
            <input maxLength={100} placeholder={t("languageExample")} value={form.languages}
              onChange={(event) => setForm({ ...form, languages: event.target.value })} />
          </label>
          <LocationPicker latitude={String(form.latitude)} longitude={String(form.longitude)}
            onChange={(latitude, longitude) => setForm({
              ...form,
              latitude: Number(latitude),
              longitude: Number(longitude),
            })} />
          <label className="directory-checkbox">
            <input type="checkbox" checked={form.onlineAvailable}
              onChange={(event) => setForm({ ...form, onlineAvailable: event.target.checked })} />
            <span>{t("onlineAvailable")}</span>
          </label>
          {error && <p className="directory-message error onboarding-error" role="alert">{error}</p>}
          <div className="directory-submit onboarding-submit">
            <button className="btn" type="submit" disabled={saving}>{saving ? t("saving") : t("doctorRegisterButton")}</button>
          </div>
        </form>
        <p className="onboarding-footer"><Link to="/login">{t("backToLogin")}</Link></p>
      </section>
    </AuthShell>
  );
}
