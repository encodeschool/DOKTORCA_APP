import { useCallback, useEffect, useState } from "react";
import DoctorCard from "../components/DoctorCard";
import MapView, { MapMarker } from "../components/MapView";
import { useI18n } from "../i18n";
import { api, NearbyDoctor, NearbyPlace, PlaceHit } from "../services/api";

const TYPES = ["DOCTORS", "CLINIC", "HOSPITAL", "LABORATORY", "PHARMACY"];
const COLORS: Record<string, string> = { DOCTORS: "#0c8176", CLINIC: "#42a99d", HOSPITAL: "#b83c4a", LABORATORY: "#c58a1b", PHARMACY: "#64872e" };

/** Doctors, clinics, hospitals, laboratories and pharmacies on an OpenStreetMap map. */
export default function MapPage() {
  const { t } = useI18n();
  const [center, setCenter] = useState<[number, number]>([41.3111, 69.2797]);
  const [pending, setPending] = useState<[number, number] | null>(null);
  const [type, setType] = useState("DOCTORS");
  const [radius, setRadius] = useState(5);
  const [live, setLive] = useState(false);
  const [city, setCity] = useState("");
  const [doctors, setDoctors] = useState<NearbyDoctor[]>([]);
  const [places, setPlaces] = useState<(NearbyPlace | PlaceHit)[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  const load = useCallback(() => {
    setLoading(true); setError(null);
    const [lat, lon] = center;
    let job: Promise<void>;
    if (type === "DOCTORS") {
      job = api.nearbyDoctors(lat, lon, radius).then((d) => { setDoctors(d); setPlaces([]); });
    } else {
      const request: Promise<(NearbyPlace | PlaceHit)[]> = live
        ? api.discover(lat, lon, radius, type)
        : api.nearbyPlaces(lat, lon, radius, type);
      job = request.then((p) => { setPlaces(p); setDoctors([]); });
    }
    job.catch((e: { message: string }) => setError(e.message)).finally(() => setLoading(false));
  }, [center, type, radius, live]);

  useEffect(load, [load]);

  async function searchCity() {
    try {
      const found = await api.geocode(city);
      if (found[0]) setCenter([found[0].latitude, found[0].longitude]);
    } catch (e) { setError((e as { message: string }).message); }
  }

  const markers: MapMarker[] = [
    ...doctors.map((d) => ({ id: `d${d.id}`, lat: d.latitude, lon: d.longitude, label: `${d.fullName} · ${d.specialization}`, color: COLORS.DOCTORS })),
    ...places.map((p, i) => ({ id: `p${i}`, lat: p.latitude, lon: p.longitude, label: p.name, color: COLORS[type] })),
  ];

  return (
    <>
      <h1>{t("map")}</h1>
      <div style={{ display: "flex", gap: 8, flexWrap: "wrap", marginBottom: 12 }}>
        <input placeholder={t("searchPlace")} value={city} onChange={(e) => setCity(e.target.value)} onKeyDown={(e) => e.key === "Enter" && searchCity()} />
        <button className="btn" onClick={searchCity}>{t("search")}</button>
        <select value={type} onChange={(e) => setType(e.target.value)}>{TYPES.map((x) => <option key={x}>{x}</option>)}</select>
        <select value={radius} onChange={(e) => setRadius(Number(e.target.value))} aria-label={t("radius")}>
          {[1, 5, 10, 25].map((r) => <option key={r} value={r}>{r} km</option>)}
        </select>
        {type !== "DOCTORS" && (
          <label><input type="checkbox" checked={live} onChange={(e) => setLive(e.target.checked)} /> {t("liveOsm")}</label>
        )}
        {pending && <button className="btn" onClick={() => { setCenter(pending); setPending(null); }}>{t("searchArea")}</button>}
      </div>
      <MapView center={center} markers={markers} onMoved={(la, lo) => setPending([la, lo])} />
      {loading && <p>{t("loading")}</p>}
      {error && <p className="error" role="alert">{error}</p>}
      {!loading && !error && markers.length === 0 && <p>{t("empty")}</p>}
      <div className="grid" style={{ marginTop: 16 }}>
        {doctors.map((d) => <DoctorCard key={d.id} doctor={d} />)}
        {places.map((p, i) => (
          <div className="card" key={i}>
            <h3 style={{ margin: 0 }}>{p.name}</h3>
            <p style={{ color: "var(--muted)" }}>{p.address ?? ""}</p>
            <strong>{p.distanceKm.toFixed(1)} km</strong>
          </div>
        ))}
      </div>
    </>
  );
}
