import { FormEvent, useCallback, useEffect, useState } from "react";
import { IconType } from "react-icons";
import {
  FiActivity,
  FiBriefcase,
  FiExternalLink,
  FiHome,
  FiMail,
  FiMapPin,
  FiNavigation,
  FiPlusSquare,
  FiSearch,
  FiSliders,
  FiUser,
} from "react-icons/fi";
import DoctorCard from "../components/DoctorCard";
import MapView, { MapMarker } from "../components/MapView";
import MapPopupCard from "../components/MapPopupCard";
import { useI18n } from "../i18n";
import { api, NearbyDoctor, NearbyPlace } from "../services/api";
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
const LABELS: Record<string, "all" | "clinic" | "hospital" | "laboratory" | "pharmacy"> = {
  DOCTORS: "all", CLINIC: "clinic", HOSPITAL: "hospital", LABORATORY: "laboratory", PHARMACY: "pharmacy",
};
const COLORS: Record<string, string> = { DOCTORS: "#0c8176", CLINIC: "#42a99d", HOSPITAL: "#b83c4a", LABORATORY: "#c58a1b", PHARMACY: "#64872e" };
const TYPE_ICONS: Record<string, IconType> = {
  DOCTORS: FiUser, CLINIC: FiHome, HOSPITAL: FiPlusSquare, LABORATORY: FiActivity, PHARMACY: FiBriefcase,
};

type PlaceContactAction = { href: string; type: "email" | "website" };

function normalizePlaceContact(value?: string): PlaceContactAction | null {
  const contact = value?.trim();
  if (!contact) return null;

  const isWebUrl = /^https?:\/\//i.test(contact);
  const isEmail = /^mailto:/i.test(contact) || (contact.includes("@") && !isWebUrl);
  if (isEmail) {
    const email = contact
      .replace(/^mailto:/i, "")
      .match(/[^\s<>(),;]+@[^\s<>(),;]+/)?.[0]
      ?.replace(/[.,;:]+$/, "");
    return email ? { href: `mailto:${email}`, type: "email" } : null;
  }

  const candidate = /^[a-z][a-z\d+.-]*:\/\//i.test(contact)
    ? contact
    : `https://${contact}`;
  try {
    const url = new URL(candidate);
    if (url.protocol !== "http:" && url.protocol !== "https:") return null;
    return { href: url.href, type: "website" };
  } catch {
    return null;
  }
}

function placeContactActions(place: NearbyPlace): PlaceContactAction[] {
  const unique = new Map<string, PlaceContactAction>();
  for (const rawContact of [place.website, place.email]) {
    const action = normalizePlaceContact(rawContact);
    if (action) unique.set(action.href, action);
  }
  return [...unique.values()];
}

function openPlaceContact(action: PlaceContactAction) {
  if (action.type === "email") {
    window.location.href = action.href;
    return;
  }
  window.open(action.href, "_blank", "noopener,noreferrer");
}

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
  const [myLocation, setMyLocation] = useState<[number, number] | null>(null);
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

  const load = useCallback(() => {
    setLoading(true);
    setError(null);
    setRouteError(null);
    setRoute(null);
    setRouteSummary(null);
    setRouteDestination(null);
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
      (pos) => {
        const location: [number, number] = [pos.coords.latitude, pos.coords.longitude];
        setMyLocation(location);
        setCenter(location);
      },
      () => setLocationNote(true)
    );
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
      if (origin) setLocationNote(false);
      const result = origin ? await getRoute(origin, destination, mode) : null;
      setRoute(result?.points ?? null);
      setRouteSummary(result);
      setMoved(null);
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

  async function searchCity() {
    if (!city.trim()) return;
    try {
      const found = await api.geocode(city);
      if (found[0]) setCenter([found[0].latitude, found[0].longitude]);
    } catch (e) {
      setError((e as { message: string }).message);
    }
  }

  function submitCitySearch(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    void searchCity();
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
    ...places.map((place) => ({
      id: `p${place.id}`,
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
          imageUrl={place.imageUrl}
          details={<>
            {place.address && <p>{place.address}</p>}
            {place.openingHours && <p>{place.openingHours}</p>}
            {place.phone && <p>{place.phone}</p>}
            {place.website && <a href={place.website} target="_blank" rel="noreferrer">{place.website}</a>}
            {place.email && <a href={`mailto:${place.email}`}>{place.email}</a>}
          </>}
          footer={<strong>{place.distanceKm.toFixed(1)} km</strong>}
          routeLabel={routingId === `p${place.id}` ? t("routeLoading") : t("route")}
          routeLoading={routingId === `p${place.id}`}
          routeDisabled={routingId !== null}
          onRoute={() => { void showRoute(`p${place.id}`, place.name, [place.latitude, place.longitude]); }}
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

  const resultCount = doctors.length + places.length;

  return (
    <div className="doctor-map">
      <div className="doctor-map-workspace">
        <aside className="doctor-map-sidebar" aria-label={t("doctors")}>
          <div className="doctor-map-sidebar-heading">
            <div>
              <h1>{t("doctors")}</h1>
              <p>{resultCount} {t("results")}</p>
            </div>
            <select value={radius} onChange={(event) => setRadius(Number(event.target.value))} aria-label={t("radius")}>
              {[1, 5, 10, 25].map((value) => <option key={value} value={value}>{value} km</option>)}
            </select>
          </div>
          <form className="doctor-map-search" role="search" onSubmit={submitCitySearch}>
            <input
              placeholder={t("searchCity")}
              value={city}
              onChange={(event) => setCity(event.target.value)}
              aria-label={t("searchCity")}
            />
            <button className="btn" type="submit"><FiSearch aria-hidden="true" />{t("search")}</button>
          </form>
          <button className="btn secondary doctor-map-location" onClick={useMyLocation}>
            <FiNavigation aria-hidden="true" /> {t("useMyLocation")}
          </button>
          {locationNote && <p className="error doctor-map-message" role="alert">{t("mapLocationUnavailable")}</p>}
          {routeError && <p className="error doctor-map-message" role="alert">{routeError}</p>}
          {specializationError && <p className="error doctor-map-message" role="alert">{specializationError}</p>}
          {error && <p className="error doctor-map-message" role="alert">{error}</p>}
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
          <div className="doctor-map-results" aria-live="polite">
            {loading ? <p className="muted">{t("loading")}</p> : resultCount === 0 && !error ? <p className="muted">{t("empty")}</p> : (
              <>
                {doctors.map((doctor) => (
                  <div className="doctor-map-result" key={doctor.id}>
                    <DoctorCard
                      doctor={doctor}
                      routeLoading={routingId === `d${doctor.id}`}
                      routeDisabled={routingId !== null}
                      onRoute={() => { void showRoute(`d${doctor.id}`, doctor.fullName, [doctor.latitude, doctor.longitude]); }}
                    />
                  </div>
                ))}
                {places.map((place) => {
                  const contacts = placeContactActions(place);
                  return (
                    <article className="doctor-map-place card" key={place.id}>
                      <h2>{place.name}</h2>
                      <p className="muted">{place.address ?? ""}</p>
                      {place.openingHours && <p className="muted">{place.openingHours}</p>}
                      {place.phone && <p className="muted">{place.phone}</p>}
                      {contacts.length > 0 && (
                        <div className="doctor-map-place-contact-actions">
                          {contacts.map((contact) => {
                            const label = t(
                              contact.type === "email" ? "emailPlaceAction" : "openPlaceWebsite",
                            );
                            return (
                              <button
                                type="button"
                                className="btn secondary doctor-map-contact-button"
                                key={contact.href}
                                aria-label={label}
                                title={label}
                                onClick={() => openPlaceContact(contact)}
                              >
                                {contact.type === "email"
                                  ? <FiMail aria-hidden="true" />
                                  : <FiExternalLink aria-hidden="true" />}
                              </button>
                            );
                          })}
                        </div>
                      )}
                      <div className="doctor-map-place-actions">
                        <strong>{place.distanceKm.toFixed(1)} km</strong>
                        <button
                          type="button"
                          className="btn secondary"
                          disabled={routingId !== null}
                          onClick={() => { void showRoute(`p${place.id}`, place.name, [place.latitude, place.longitude]); }}
                        >
                          <FiNavigation aria-hidden="true" />
                          {routingId === `p${place.id}` ? t("routeLoading") : t("route")}
                        </button>
                      </div>
                    </article>
                  );
                })}
              </>
            )}
          </div>
        </aside>
        <div className="doctor-map-map-area">
          <div className="doctor-map-toolbar">
            <div className="doctor-map-filter-section">
              <h2 id="doctor-map-type-heading"><FiSliders aria-hidden="true" />{t("careType")}</h2>
              <div className="doctor-map-filters" role="group" aria-labelledby="doctor-map-type-heading">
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
                      {t(LABELS[value])}
                    </button>
                  );
                })}
              </div>
            </div>
            {type === "DOCTORS" && (
              <div className="doctor-map-filter-section doctor-map-specialization-section">
                <h2 id="doctor-map-specialization-heading"><FiActivity aria-hidden="true" />{t("specialization")}</h2>
                <div className="doctor-map-specialties" role="group" aria-labelledby="doctor-map-specialization-heading">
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
            )}
          </div>
          <section className="doctor-map-canvas" aria-label={t("map")}>
          <MapView
            center={center}
            markers={markers}
            route={route}
            fullHeight
            onMoved={(lat, lon) => {
              if (Math.abs(lat - center[0]) > 0.0001 || Math.abs(lon - center[1]) > 0.0001) setMoved([lat, lon]);
            }}
          />
          {moved && (
            <button className="btn doctor-map-area-search" onClick={() => { setCenter(moved); setMoved(null); }}>
              <FiMapPin aria-hidden="true" />
              {t("searchArea")}
            </button>
          )}
          </section>
        </div>
      </div>
    </div>
  );
}
