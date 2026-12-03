import { useCallback, useEffect, useState } from "react";
import DoctorCard from "../components/DoctorCard";
import MapView, { MapMarker } from "../components/MapView";
import { useI18n } from "../i18n";
import { api, NearbyDoctor, NearbyPlace } from "../services/api";

const TYPES = ["DOCTORS", "CLINIC", "HOSPITAL", "LABORATORY", "PHARMACY"];
const LABELS: Record<string, "all" | "clinic" | "hospital" | "laboratory" | "pharmacy"> = {
  DOCTORS: "all", CLINIC: "clinic", HOSPITAL: "hospital", LABORATORY: "laboratory", PHARMACY: "pharmacy",
};
const COLORS: Record<string, string> = { DOCTORS: "#0c8176", CLINIC: "#42a99d", HOSPITAL: "#b83c4a", LABORATORY: "#c58a1b", PHARMACY: "#64872e" };
const DEFAULT_SPECIALIZATIONS = ["Pediatrics", "Cardiology", "Dermatology", "Therapy"];
const FALLBACK: [number, number] = [41.3111, 69.2797]; // central Tashkent

/** Find a doctor near me: OpenStreetMap map + list, filters, city search, "search this area". */
export default function DoctorsPage() {
  const { t } = useI18n();
  const [center, setCenter] = useState<[number, number]>(FALLBACK);
  const [moved, setMoved] = useState<[number, number] | null>(null);
  const [type, setType] = useState("DOCTORS");
  const [specialization, setSpecialization] = useState("");
  const [specializations, setSpecializations] = useState(DEFAULT_SPECIALIZATIONS);
  const [specializationError, setSpecializationError] = useState<string | null>(null);
  const [radius, setRadius] = useState(5);
  const [city, setCity] = useState("");
  const [doctors, setDoctors] = useState<NearbyDoctor[]>([]);
  const [places, setPlaces] = useState<NearbyPlace[]>([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [locationNote, setLocationNote] = useState(false);

  const load = useCallback(() => {
    setLoading(true);
    setError(null);
    const [lat, lon] = center;
    const job: Promise<void> = type === "DOCTORS"
      ? api.nearbyDoctors(lat, lon, radius, specialization || undefined).then((d) => { setDoctors(d); setPlaces([]); })
      : api.nearbyPlaces(lat, lon, radius, type).then((p) => { setPlaces(p); setDoctors([]); });
    job.catch((e: { message: string }) => setError(e.message)).finally(() => setLoading(false));
  }, [center, type, specialization, radius]);

  useEffect(() => { load(); }, [load]);

  useEffect(() => {
    let active = true;
    api.specializations()
      .then((items) => {
        if (active && items.length > 0) setSpecializations(items);
      })
      .catch((requestError: { message: string }) => {
        if (active) setSpecializationError(requestError.message);
      });
    return () => { active = false; };
  }, []);

  /** Asks the browser for the location. If denied, the user can still search by city. */
  function useMyLocation() {
    setLocationNote(false);
    if (!navigator.geolocation) { setLocationNote(true); return; }
    navigator.geolocation.getCurrentPosition(
      (pos) => setCenter([pos.coords.latitude, pos.coords.longitude]),
      () => setLocationNote(true)
    );
  }

  async function searchCity() {
    if (!city.trim()) return;
    try {
      const found = await api.geocode(city);
      if (found[0]) setCenter([found[0].latitude, found[0].longitude]);
    } catch (e) {
      setError((e as { message: string }).message);
    }
  }

  const markers: MapMarker[] = [
    ...doctors.map((d) => ({ id: `d${d.id}`, lat: d.latitude, lon: d.longitude, label: `${d.fullName} · ${d.specialization}`, color: COLORS.DOCTORS })),
    ...places.map((p) => ({ id: `p${p.id}`, lat: p.latitude, lon: p.longitude, label: p.name, color: COLORS[type] })),
  ];

  return (
    <>
      <h1>{t("doctors")}</h1>
      {locationNote && <p className="error">{t("locationWhy")}</p>}
      <div className="row" style={{ marginBottom: 12 }}>
        <button className="btn secondary" onClick={useMyLocation}>📍 {t("useMyLocation")}</button>
        <input placeholder={t("searchCity")} value={city} onChange={(e) => setCity(e.target.value)} onKeyDown={(e) => e.key === "Enter" && searchCity()} />
        <button className="btn" onClick={searchCity}>{t("search")}</button>
        <select value={radius} onChange={(e) => setRadius(Number(e.target.value))} aria-label={t("radius")}>
          {[1, 5, 10, 25].map((r) => <option key={r} value={r}>{r} km</option>)}
        </select>
        {moved && <button className="btn" onClick={() => { setCenter(moved); setMoved(null); }}>{t("searchArea")}</button>}
      </div>
      <div className="row" style={{ marginBottom: 12 }}>
        {TYPES.map((x) => <button key={x} className={`chip ${type === x ? "on" : ""}`} onClick={() => setType(x)}>{t(LABELS[x])}</button>)}
        {type === "DOCTORS" && specializations.map((s) => (
          <button key={s} className={`chip ${specialization === s ? "on" : ""}`} onClick={() => setSpecialization(specialization === s ? "" : s)}>{s}</button>
        ))}
      </div>
      {specializationError && <p className="error" role="alert">{specializationError}</p>}
      <MapView center={center} markers={markers} onMoved={(la, lo) => setMoved([la, lo])} />
      {loading && <p>{t("loading")}</p>}
      {error && <p className="error" role="alert">{error}</p>}
      {!loading && !error && markers.length === 0 && <p>{t("empty")}</p>}
      <div className="grid" style={{ marginTop: 16 }}>
        {doctors.map((d) => <DoctorCard key={d.id} doctor={d} />)}
        {places.map((p) => (
          <div className="card" key={p.id}>
            <h3 style={{ margin: 0 }}>{p.name}</h3>
            <p className="muted">{p.address ?? ""}</p>
            <strong>{p.distanceKm.toFixed(1)} km</strong>
          </div>
        ))}
      </div>
    </>
  );
}
