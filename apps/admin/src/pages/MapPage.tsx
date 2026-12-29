import { useCallback, useEffect, useState } from "react";
import { IconType } from "react-icons";
import { FiActivity, FiBriefcase, FiHome, FiMapPin, FiNavigation, FiPlusSquare, FiSearch, FiSliders, FiUser } from "react-icons/fi";
import DoctorCard from "../components/DoctorCard";
import MapView, { MapMarker } from "../components/MapView";
import MapPopupCard from "../components/MapPopupCard";
import { useI18n } from "../i18n";
import { api, NearbyDoctor, NearbyPlace, PlaceHit } from "../services/api";
import { MAP_MARKER_KIND_BY_TYPE } from "../../../shared/mapMarkerKinds";
import RoutePlanner from "../components/RoutePlanner";
import {
  getCurrentBrowserLocation,
  getRoute,
  RoutePoint,
  RouteResult,
  TravelMode,
} from "../../../shared/routeService";

const TYPES = ["DOCTORS", "CLINIC", "HOSPITAL", "LABORATORY", "PHARMACY"];
const COLORS: Record<string, string> = { DOCTORS: "#0c8176", CLINIC: "#42a99d", HOSPITAL: "#b83c4a", LABORATORY: "#c58a1b", PHARMACY: "#64872e" };
const TYPE_LABELS: Record<string, "doctors" | "clinic" | "hospital" | "laboratory" | "pharmacy"> = {
  DOCTORS: "doctors", CLINIC: "clinic", HOSPITAL: "hospital", LABORATORY: "laboratory", PHARMACY: "pharmacy",
};
const TYPE_ICONS: Record<string, IconType> = {
  DOCTORS: FiUser, CLINIC: FiHome, HOSPITAL: FiPlusSquare, LABORATORY: FiActivity, PHARMACY: FiBriefcase,
};

/** Doctors, clinics, hospitals, laboratories and pharmacies on an OpenStreetMap map. */
export default function MapPage() {
  const { t } = useI18n();
  const [center, setCenter] = useState<[number, number]>([41.3111, 69.2797]);
  const [pending, setPending] = useState<[number, number] | null>(null);
  const [type, setType] = useState("DOCTORS");
  const [specialization, setSpecialization] = useState("");
  const [specializations, setSpecializations] = useState<string[]>([]);
  const [specializationError, setSpecializationError] = useState<string | null>(null);
  const [radius, setRadius] = useState(5);
  const [live, setLive] = useState(false);
  const [city, setCity] = useState("");
  const [doctors, setDoctors] = useState<NearbyDoctor[]>([]);
  const [places, setPlaces] = useState<(NearbyPlace | PlaceHit)[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const [route, setRoute] = useState<RoutePoint[] | null>(null);
  const [routeSummary, setRouteSummary] = useState<RouteResult | null>(null);
  const [routeDestination, setRouteDestination] = useState<{
    id: string;
    name: string;
    point: RoutePoint;
  } | null>(null);
  const [travelMode, setTravelMode] = useState<TravelMode>("car");
  const [routeError, setRouteError] = useState<string | null>(null);
  const [routingId, setRoutingId] = useState<string | null>(null);
  const [myLocation, setMyLocation] = useState<RoutePoint | null>(null);

  const load = useCallback(() => {
    setLoading(true); setError(null); setRouteError(null); setRoute(null); setRouteSummary(null); setRouteDestination(null);
    const [lat, lon] = center;
    let job: Promise<void>;
    if (type === "DOCTORS") {
      job = api.nearbyDoctors(lat, lon, radius, specialization || undefined).then((d) => { setDoctors(d); setPlaces([]); });
    } else {
      const request: Promise<(NearbyPlace | PlaceHit)[]> = live
        ? api.discover(lat, lon, radius, type)
        : api.nearbyPlaces(lat, lon, radius, type);
      job = request.then((p) => { setPlaces(p); setDoctors([]); });
    }
    job.catch((e: { message: string }) => setError(e.message)).finally(() => setLoading(false));
  }, [center, type, radius, live, specialization]);

  useEffect(load, [load]);

  useEffect(() => {
    let active = true;
    api.specializations()
      .then((items) => {
        if (active) setSpecializations(items);
      })
      .catch((requestError: { message: string }) => {
        if (active) setSpecializationError(requestError.message);
      });
    return () => { active = false; };
  }, []);

  async function searchCity() {
    if (!city.trim()) return;
    try {
      const found = await api.geocode(city);
      if (found[0]) setCenter([found[0].latitude, found[0].longitude]);
    } catch (e) { setError((e as { message: string }).message); }
  }

  async function showRoute(
    id: string,
    name: string,
    destination: RoutePoint,
    mode: TravelMode = "car",
  ) {
    if (routingId !== null) return;
    setRouteError(null);
    setRoute(null);
    setRouteSummary(null);
    setRouteDestination({ id, name, point: destination });
    setTravelMode(mode);
    setRoutingId(id);
    let origin = myLocation;
    try {
      if (!origin && mode !== "transit") {
        origin = await getCurrentBrowserLocation();
        setMyLocation(origin);
      }
      const result = origin ? await getRoute(origin, destination, mode) : null;
      setRoute(result?.points ?? null);
      setRouteSummary(result);
      setPending(null);
    } catch {
      setRouteError(origin ? t("routeFailed") : t("routeLocationUnavailable"));
    } finally {
      setRoutingId(null);
    }
  }

  function changeTravelMode(mode: TravelMode) {
    if (!routeDestination || routingId !== null) return;
    setTravelMode(mode);
    void showRoute(
      routeDestination.id,
      routeDestination.name,
      routeDestination.point,
      mode,
    );
  }

  const markers: MapMarker[] = [
    ...doctors.map((doctor) => ({
      id: `d${doctor.id}`,
      lat: doctor.latitude,
      lon: doctor.longitude,
      label: doctor.fullName,
      color: COLORS.DOCTORS,
      kind: "doctor" as const,
      popup: (
        <MapPopupCard
          kind="doctor"
          title={doctor.fullName}
          subtitle={doctor.specialization}
          imageUrl={doctor.imageUrl}
          details={<>
            <p>{doctor.clinicName}</p>
            <p>{doctor.distanceKm.toFixed(1)} km</p>
          </>}
          footer={<strong>{doctor.consultationPrice.toLocaleString()} UZS</strong>}
          routeLabel={routingId === `d${doctor.id}` ? t("routeLoading") : t("route")}
          routeLoading={routingId === `d${doctor.id}`}
          routeDisabled={routingId !== null}
          onRoute={() => { void showRoute(`d${doctor.id}`, doctor.fullName, [doctor.latitude, doctor.longitude]); }}
        />
      ),
    })),
    ...places.map((place, index) => ({
      id: `p${index}`,
      lat: place.latitude,
      lon: place.longitude,
      label: place.name,
      color: COLORS[type],
      kind: MAP_MARKER_KIND_BY_TYPE[place.type] ?? "clinic",
      popup: (
        <MapPopupCard
          kind={MAP_MARKER_KIND_BY_TYPE[place.type] ?? "clinic"}
          title={place.name}
          subtitle={place.type}
          imageUrl={"imageUrl" in place ? place.imageUrl : undefined}
          details={<>
            {place.address && <p>{place.address}</p>}
            {"openingHours" in place && place.openingHours && <p>{place.openingHours}</p>}
            {"phone" in place && place.phone && <p>{place.phone}</p>}
            {"website" in place && place.website && <a href={place.website} target="_blank" rel="noreferrer">{place.website}</a>}
            {"email" in place && place.email && <a href={`mailto:${place.email}`}>{place.email}</a>}
          </>}
          footer={<strong>{place.distanceKm.toFixed(1)} km</strong>}
          routeLabel={routingId === `p${index}` ? t("routeLoading") : t("route")}
          routeLoading={routingId === `p${index}`}
          routeDisabled={routingId !== null}
          onRoute={() => { void showRoute(`p${index}`, place.name, [place.latitude, place.longitude]); }}
        />
      ),
    })),
    ...(myLocation ? [{
      id: "my-location",
      lat: myLocation[0],
      lon: myLocation[1],
      label: t("yourLocation"),
      color: COLORS.DOCTORS,
      kind: "doctor" as const,
      isCurrentLocation: true,
      popup: t("yourLocation"),
    }] : []),
  ];

  return (
    <div className="admin-map-page">
      <aside className="admin-map-sidebar" aria-label={t("map")}>
        <div className="admin-map-heading">
          <div>
            <h1>{t("map")}</h1>
            <p>{doctors.length + places.length} {t("results")}</p>
          </div>
          <select value={radius} onChange={(event) => setRadius(Number(event.target.value))} aria-label={t("radius")}>
            {[1, 5, 10, 25].map((value) => <option key={value} value={value}>{value} km</option>)}
          </select>
        </div>
        <form className="admin-map-search" role="search" onSubmit={(event) => { event.preventDefault(); void searchCity(); }}>
          <input
            placeholder={t("searchPlace")}
            value={city}
            onChange={(event) => setCity(event.target.value)}
            aria-label={t("searchPlace")}
          />
          <button className="btn" type="submit"><FiSearch aria-hidden="true" />{t("search")}</button>
        </form>
        {error && <p className="error admin-map-message" role="alert">{error}</p>}
        {routeError && <p className="error admin-map-message" role="alert">{routeError}</p>}
        {specializationError && <p className="error admin-map-message" role="alert">{specializationError}</p>}
        {routeDestination && (
          <RoutePlanner
            destinationName={routeDestination.name}
            destination={routeDestination.point}
            origin={myLocation}
            mode={travelMode}
            route={routeSummary}
            loading={routingId !== null}
            labels={{
              title: t("routePlannerTitle"),
              mode: t("travelMode"),
              modes: {
                car: t("travelModeCar"),
                walking: t("travelModeWalking"),
                transit: t("travelModeTransit"),
                bicycle: t("travelModeBicycle"),
              },
              estimatedTime: t("estimatedTime"),
              distance: t("routeDistance"),
              minutes: t("minutes"),
              start: t("startNavigation"),
              transitFallback: t("transitEstimateFallback"),
              estimateUnavailable: t("routeEstimateUnavailable"),
              loading: t("routeLoading"),
            }}
            onModeChange={changeTravelMode}
          />
        )}
        <div className="admin-map-results" aria-live="polite">
          {loading ? <p className="muted">{t("loading")}</p> : markers.length === 0 && !error ? <p className="muted">{t("empty")}</p> : (
            <>
              {doctors.map((doctor) => (
                <div className="admin-map-result" key={doctor.id}>
                  <DoctorCard
                    doctor={doctor}
                    routeLoading={routingId === `d${doctor.id}`}
                    routeDisabled={routingId !== null}
                    onRoute={() => { void showRoute(`d${doctor.id}`, doctor.fullName, [doctor.latitude, doctor.longitude]); }}
                  />
                </div>
              ))}
              {places.map((place, index) => (
                <article className="admin-map-place card" key={`${place.name}-${index}`}>
                  <h2>{place.name}</h2>
                  <p className="muted">{place.address ?? ""}</p>
                  {"openingHours" in place && place.openingHours && <p className="muted">{place.openingHours}</p>}
                  {"phone" in place && place.phone && <p className="muted">{place.phone}</p>}
                  {"website" in place && place.website && <a href={place.website} target="_blank" rel="noreferrer">{place.website}</a>}
                  {"email" in place && place.email && <a href={`mailto:${place.email}`}>{place.email}</a>}
                  <div className="admin-map-place-actions">
                    <strong>{place.distanceKm.toFixed(1)} km</strong>
                    <button
                      type="button"
                      className="btn secondary"
                      disabled={routingId !== null}
                      onClick={() => { void showRoute(`p${index}`, place.name, [place.latitude, place.longitude]); }}
                    >
                      <FiNavigation aria-hidden="true" />
                      {routingId === `p${index}` ? t("routeLoading") : t("route")}
                    </button>
                  </div>
                </article>
              ))}
            </>
          )}
        </div>
      </aside>
      <div className="admin-map-map-area">
        <div className="admin-map-toolbar">
          <div className="admin-map-filter-section">
            <h2 id="admin-map-type-heading"><FiSliders aria-hidden="true" />{t("careType")}</h2>
            <div className="admin-map-filters" role="group" aria-labelledby="admin-map-type-heading">
              {TYPES.map((value) => {
                const TypeIcon = TYPE_ICONS[value];
                return (
                  <button
                    type="button"
                    key={value}
                    className={`chip ${type === value ? "on" : ""}`}
                    onClick={() => setType(value)}
                    aria-pressed={type === value}
                  >
                    <TypeIcon aria-hidden="true" />
                    {t(TYPE_LABELS[value])}
                  </button>
                );
              })}
            </div>
          </div>
          {type === "DOCTORS" ? (
            <div className="admin-map-filter-section admin-map-specialization-section">
              <h2 id="admin-map-specialization-heading"><FiActivity aria-hidden="true" />{t("specialization")}</h2>
              <div className="admin-map-specialties" role="group" aria-labelledby="admin-map-specialization-heading">
                <button
                  type="button"
                  className={`chip ${specialization === "" ? "on" : ""}`}
                  onClick={() => setSpecialization("")}
                  aria-pressed={specialization === ""}
                >
                  {t("anySpecialization")}
                </button>
                {specializations.map((value) => (
                  <button
                    type="button"
                    key={value}
                    className={`chip ${specialization === value ? "on" : ""}`}
                    onClick={() => setSpecialization(specialization === value ? "" : value)}
                    aria-pressed={specialization === value}
                  >
                    {value}
                  </button>
                ))}
              </div>
            </div>
          ) : (
            <label className="admin-map-live">
              <input type="checkbox" checked={live} onChange={(event) => setLive(event.target.checked)} />
              {t("liveOsm")}
            </label>
          )}
        </div>
        <section className="admin-map-canvas" aria-label={t("map")}>
        <MapView
          center={center}
          markers={markers}
          route={route}
          onMoved={(lat, lon) => {
            if (Math.abs(lat - center[0]) > 0.0001 || Math.abs(lon - center[1]) > 0.0001) setPending([lat, lon]);
          }}
          fullHeight
        />
        {pending && (
          <button className="btn admin-map-area-search" onClick={() => { setCenter(pending); setPending(null); }}>
            <FiMapPin aria-hidden="true" />
            {t("searchArea")}
          </button>
        )}
        </section>
      </div>
    </div>
  );
}
