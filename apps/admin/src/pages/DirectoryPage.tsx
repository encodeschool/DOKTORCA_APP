import { FormEvent, useEffect, useMemo, useState } from "react";
import { useI18n } from "../i18n";
import { api, DoctorApplication, FacilityType, ManagedDoctor, ManagedPlace, NewDoctor, NewPlace } from "../services/api";
import LocationPicker from "../components/LocationPicker";

type DirectoryTab = "doctors" | "facilities" | "applications";
type DoctorForm = Omit<NewDoctor, "latitude" | "longitude" | "experienceYears" | "consultationPrice"> & {
  latitude: string;
  longitude: string;
  experienceYears: string;
  consultationPrice: string;
};
type PlaceForm = Omit<NewPlace, "latitude" | "longitude"> & { latitude: string; longitude: string };

const PLACE_TYPES: FacilityType[] = ["CLINIC", "HOSPITAL", "LABORATORY", "PHARMACY"];
const COMMON_SPECIALIZATIONS = [
  "Pediatrics", "Cardiology", "Dermatology", "Therapy", "Family medicine",
  "Neurology", "Oncology", "Orthopedics", "Dentistry",
];

const EMPTY_DOCTOR: DoctorForm = {
  fullName: "",
  specialization: "",
  clinicName: "",
  address: "",
  city: "",
  latitude: "",
  longitude: "",
  experienceYears: "",
  consultationPrice: "",
  languages: "",
  onlineAvailable: false,
  email: "",
};

const EMPTY_PLACE: PlaceForm = {
  type: "CLINIC",
  name: "",
  address: "",
  city: "",
  phone: "",
  openingHours: "",
  latitude: "",
  longitude: "",
};

function messageOf(error: unknown, fallback: string): string {
  if (typeof error === "object" && error !== null && "message" in error && typeof error.message === "string") {
    const details = "details" in error && Array.isArray(error.details)
      ? error.details.filter((detail): detail is string => typeof detail === "string")
      : [];
    return details.length > 0 ? `${error.message}: ${details.join("; ")}` : error.message;
  }
  return fallback;
}

function facilityLabel(type: FacilityType, t: (key: "clinic" | "hospital" | "laboratory" | "pharmacy") => string) {
  switch (type) {
    case "CLINIC": return t("clinic");
    case "HOSPITAL": return t("hospital");
    case "LABORATORY": return t("laboratory");
    case "PHARMACY": return t("pharmacy");
  }
}

export default function DirectoryPage() {
  const { t } = useI18n();
  const [tab, setTab] = useState<DirectoryTab>("doctors");
  const [doctors, setDoctors] = useState<ManagedDoctor[]>([]);
  const [places, setPlaces] = useState<ManagedPlace[]>([]);
  const [applications, setApplications] = useState<DoctorApplication[]>([]);
  const [doctorForm, setDoctorForm] = useState<DoctorForm>(EMPTY_DOCTOR);
  const [placeForm, setPlaceForm] = useState<PlaceForm>(EMPTY_PLACE);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  useEffect(() => {
    let active = true;
    Promise.all([api.adminDoctors(), api.adminPlaces(), api.doctorApplications()])
      .then(([doctorRows, placeRows, applicationRows]) => {
        if (active) {
          setDoctors(doctorRows);
          setPlaces(placeRows);
          setApplications(applicationRows);
        }
      })
      .catch((requestError: unknown) => {
        if (active) setError(messageOf(requestError, t("requestFailed")));
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => { active = false; };
  }, []);

  const specializations = useMemo(
    () => Array.from(new Set([...COMMON_SPECIALIZATIONS, ...doctors.map((doctor) => doctor.specialization)])).sort(),
    [doctors],
  );
  const clinicNames = useMemo(
    () => Array.from(new Set(places.filter((place) => place.type === "CLINIC" || place.type === "HOSPITAL").map((place) => place.name))),
    [places],
  );

  async function submitDoctor(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setSaving(true);
    setError(null);
    setSuccess(null);
    try {
      const { latitude, longitude, experienceYears, consultationPrice, ...profile } = doctorForm;
      const email = doctorForm.email?.trim() ?? "";
      const created = await api.createDoctor({
        ...profile,
        ...(email ? { email } : {}),
        latitude: Number(latitude),
        longitude: Number(longitude),
        experienceYears: Number(experienceYears),
        consultationPrice: Number(consultationPrice),
      });
      setDoctors((current) => [created, ...current]);
      setDoctorForm(EMPTY_DOCTOR);
      setSuccess(email ? t("doctorCreatedWithInvite") : t("doctorCreated"));
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    } finally {
      setSaving(false);
    }
  }

  async function approveApplication(application: DoctorApplication) {
    setSaving(true);
    setError(null);
    setSuccess(null);
    try {
      const doctor = await api.approveDoctorApplication(application.id);
      setApplications((current) => current.filter((item) => item.id !== application.id));
      setDoctors((current) => [doctor, ...current]);
      setSuccess(t("applicationApproved"));
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    } finally {
      setSaving(false);
    }
  }

  async function submitPlace(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setSaving(true);
    setError(null);
    setSuccess(null);
    try {
      const created = await api.createPlace({
        ...placeForm,
        latitude: Number(placeForm.latitude),
        longitude: Number(placeForm.longitude),
      });
      setPlaces((current) => [created, ...current]);
      setPlaceForm(EMPTY_PLACE);
      setSuccess(t("facilityCreated"));
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    } finally {
      setSaving(false);
    }
  }

  return (
    <>
      <header className="page-heading">
        <div>
          <p className="eyebrow">{t("stats")}</p>
          <h1>{t("directory")}</h1>
          <p className="page-intro">{t("directoryIntro")}</p>
        </div>
      </header>

      <div className="directory-tabs" role="tablist" aria-label={t("directory")}>
        <button type="button" className={`directory-tab${tab === "doctors" ? " active" : ""}`}
          role="tab" aria-selected={tab === "doctors"} onClick={() => { setTab("doctors"); setError(null); setSuccess(null); }}>
          {t("doctors")}
        </button>
        <button type="button" className={`directory-tab${tab === "facilities" ? " active" : ""}`}
          role="tab" aria-selected={tab === "facilities"} onClick={() => { setTab("facilities"); setError(null); setSuccess(null); }}>
          {t("facilities")}
        </button>
        <button type="button" className={`directory-tab${tab === "applications" ? " active" : ""}`}
          role="tab" aria-selected={tab === "applications"} onClick={() => { setTab("applications"); setError(null); setSuccess(null); }}>
          {t("doctorApplications")} <span className="tab-count">{applications.length}</span>
        </button>
      </div>

      {error && <p className="directory-message error" role="alert">{error}</p>}
      {success && <p className="directory-message success" role="status">{success}</p>}

      {tab === "doctors" ? (
        <div className="directory-layout">
          <section className="card directory-form-card" aria-labelledby="doctor-form-heading">
            <div className="directory-section-heading">
              <h2 id="doctor-form-heading">{t("addDoctor")}</h2>
              <p>{t("doctorAccountNote")}</p>
            </div>
            <form className="directory-fields" onSubmit={submitDoctor}>
              <label className="directory-field">
                <span>{t("doctorName")}</span>
                <input required maxLength={150} autoComplete="name" value={doctorForm.fullName}
                  onChange={(event) => setDoctorForm({ ...doctorForm, fullName: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("specialization")}</span>
                <input required maxLength={80} list="doctor-specializations" value={doctorForm.specialization}
                  onChange={(event) => setDoctorForm({ ...doctorForm, specialization: event.target.value })} />
                <datalist id="doctor-specializations">{specializations.map((item) => <option key={item} value={item} />)}</datalist>
              </label>
              <label className="directory-field">
                <span>{t("clinicName")}</span>
                <input required maxLength={150} list="clinic-names" value={doctorForm.clinicName}
                  onChange={(event) => setDoctorForm({ ...doctorForm, clinicName: event.target.value })} />
                <datalist id="clinic-names">{clinicNames.map((name) => <option key={name} value={name} />)}</datalist>
              </label>
              <label className="directory-field">
                <span>{t("doctorInvitationEmail")}</span>
                <input type="email" maxLength={255} autoComplete="email" value={doctorForm.email ?? ""}
                  onChange={(event) => setDoctorForm({ ...doctorForm, email: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("address")}</span>
                <input maxLength={255} value={doctorForm.address}
                  onChange={(event) => setDoctorForm({ ...doctorForm, address: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("city")}</span>
                <input maxLength={80} value={doctorForm.city}
                  onChange={(event) => setDoctorForm({ ...doctorForm, city: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("experienceYears")}</span>
                <input required type="number" min="0" max="100" step="1" value={doctorForm.experienceYears}
                  onChange={(event) => setDoctorForm({ ...doctorForm, experienceYears: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("consultationPrice")}</span>
                <input required type="number" min="0" step="0.01" value={doctorForm.consultationPrice}
                  onChange={(event) => setDoctorForm({ ...doctorForm, consultationPrice: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("languages")}</span>
                <input maxLength={100} placeholder={t("languageExample")} value={doctorForm.languages}
                  onChange={(event) => setDoctorForm({ ...doctorForm, languages: event.target.value })} />
              </label>
              <LocationPicker latitude={doctorForm.latitude} longitude={doctorForm.longitude}
                onChange={(latitude, longitude) => setDoctorForm({ ...doctorForm, latitude, longitude })} />
              <label className="directory-checkbox">
                <input type="checkbox" checked={doctorForm.onlineAvailable}
                  onChange={(event) => setDoctorForm({ ...doctorForm, onlineAvailable: event.target.checked })} />
                <span>{t("onlineAvailable")}</span>
              </label>
              <div className="directory-submit">
                <button className="btn" type="submit" disabled={saving}>{saving ? t("saving") : t("createDoctor")}</button>
              </div>
            </form>
          </section>

          <section className="card directory-list-card" aria-labelledby="doctor-list-heading">
            <div className="directory-list-heading">
              <h2 id="doctor-list-heading">{t("doctors")}</h2>
              <span className="directory-count">{doctors.length}</span>
            </div>
            {loading ? <p className="directory-empty">{t("loadingDirectory")}</p>
              : doctors.length === 0 ? <p className="directory-empty">{t("noDoctors")}</p>
                : <ul className="directory-entries">
                  {doctors.map((doctor) => (
                    <li className="directory-entry" key={doctor.id}>
                      <div className="directory-entry-title">
                        <strong>{doctor.fullName}</strong>
                        <span className="directory-tag">{doctor.specialization}</span>
                      </div>
                      <p>{doctor.clinicName}{doctor.city ? ` · ${doctor.city}` : ""}</p>
                      <small>{doctor.experienceYears} {t("years")} · {doctor.consultationPrice.toLocaleString()} UZS</small>
                    </li>
                  ))}
                </ul>}
          </section>
        </div>
      ) : tab === "facilities" ? (
        <div className="directory-layout">
          <section className="card directory-form-card" aria-labelledby="facility-form-heading">
            <div className="directory-section-heading">
              <h2 id="facility-form-heading">{t("addFacility")}</h2>
              <p>{t("facilityIntro")}</p>
            </div>
            <form className="directory-fields" onSubmit={submitPlace}>
              <label className="directory-field">
                <span>{t("facilityType")}</span>
                <select value={placeForm.type}
                  onChange={(event) => setPlaceForm({ ...placeForm, type: event.target.value as FacilityType })}>
                  {PLACE_TYPES.map((type) => <option value={type} key={type}>{facilityLabel(type, t)}</option>)}
                </select>
              </label>
              <label className="directory-field">
                <span>{t("facilityName")}</span>
                <input required maxLength={150} value={placeForm.name}
                  onChange={(event) => setPlaceForm({ ...placeForm, name: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("address")}</span>
                <input maxLength={255} value={placeForm.address}
                  onChange={(event) => setPlaceForm({ ...placeForm, address: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("city")}</span>
                <input maxLength={80} value={placeForm.city}
                  onChange={(event) => setPlaceForm({ ...placeForm, city: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("phone")}</span>
                <input type="tel" maxLength={40} autoComplete="tel" value={placeForm.phone}
                  onChange={(event) => setPlaceForm({ ...placeForm, phone: event.target.value })} />
              </label>
              <label className="directory-field">
                <span>{t("openingHours")}</span>
                <input maxLength={100} placeholder={t("hoursExample")} value={placeForm.openingHours}
                  onChange={(event) => setPlaceForm({ ...placeForm, openingHours: event.target.value })} />
              </label>
              <LocationPicker latitude={placeForm.latitude} longitude={placeForm.longitude}
                onChange={(latitude, longitude) => setPlaceForm({ ...placeForm, latitude, longitude })} />
              <div className="directory-submit">
                <button className="btn" type="submit" disabled={saving}>{saving ? t("saving") : t("createFacility")}</button>
              </div>
            </form>
          </section>

          <section className="card directory-list-card" aria-labelledby="facility-list-heading">
            <div className="directory-list-heading">
              <h2 id="facility-list-heading">{t("facilities")}</h2>
              <span className="directory-count">{places.length}</span>
            </div>
            {loading ? <p className="directory-empty">{t("loadingDirectory")}</p>
              : places.length === 0 ? <p className="directory-empty">{t("noFacilities")}</p>
                : <ul className="directory-entries">
                  {places.map((place) => (
                    <li className="directory-entry" key={place.id}>
                      <div className="directory-entry-title">
                        <strong>{place.name}</strong>
                        <span className="directory-tag">{facilityLabel(place.type, t)}</span>
                      </div>
                      <p>{place.address ?? ""}{place.city ? ` · ${place.city}` : ""}</p>
                      <small>{place.phone ?? ""}{place.openingHours ? ` · ${place.openingHours}` : ""}</small>
                    </li>
                  ))}
                </ul>}
          </section>
        </div>
      ) : (
        <section className="card application-list-card" aria-labelledby="applications-heading">
          <div className="directory-list-heading">
            <div>
              <h2 id="applications-heading">{t("doctorApplications")}</h2>
              <p className="page-intro">{t("doctorApplicationsIntro")}</p>
            </div>
            <span className="directory-count">{applications.length}</span>
          </div>
          {loading ? <p className="directory-empty">{t("loadingDirectory")}</p>
            : applications.length === 0 ? <p className="directory-empty">{t("noPendingApplications")}</p>
              : <ul className="directory-entries">
                {applications.map((application) => (
                  <li className="directory-entry application-entry" key={application.id}>
                    <div className="directory-entry-title">
                      <strong>{application.fullName}</strong>
                      <span className="directory-tag">{application.specialization}</span>
                    </div>
                    <p>{application.email} · {application.clinicName}</p>
                    <small>
                      {application.experienceYears} {t("years")} · {application.consultationPrice.toLocaleString()} UZS
                      {application.city ? ` · ${application.city}` : ""}
                    </small>
                    <button className="btn application-approve" type="button" disabled={saving}
                      onClick={() => approveApplication(application)}>
                      {t("approveApplication")}
                    </button>
                  </li>
                ))}
              </ul>}
        </section>
      )}
    </>
  );
}
