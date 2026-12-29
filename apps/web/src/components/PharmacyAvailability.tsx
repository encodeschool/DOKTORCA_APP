import { useEffect, useMemo, useState } from "react";
import { FiClock, FiMapPin, FiNavigation, FiX } from "react-icons/fi";
import MapView, { MapMarker } from "./MapView";
import RoutePlanner from "./RoutePlanner";
import { useI18n } from "../i18n";
import { api, PharmacyCatalogOffer } from "../services/api";
import {
  getCurrentBrowserLocation,
  getRoute,
  RoutePoint,
  RouteResult,
  TravelMode,
} from "../../../shared/routeService";

interface Props {
  medicine: string;
  onClose: () => void;
}

interface ResolvedOffer extends PharmacyCatalogOffer {
  mapLatitude: number | null;
  mapLongitude: number | null;
  calculatedDistanceKm: number | null;
}

type SortMode = "PRICE" | "NEAREST";

function haversineKm(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const radians = (value: number) => value * Math.PI / 180;
  const dLat = radians(lat2 - lat1);
  const dLon = radians(lon2 - lon1);
  const a = Math.sin(dLat / 2) ** 2
    + Math.cos(radians(lat1)) * Math.cos(radians(lat2)) * Math.sin(dLon / 2) ** 2;
  return 6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function destination(offer: PharmacyCatalogOffer): string {
  return [offer.pharmacyName, offer.pharmacyAddress, offer.pharmacyCity, "Uzbekistan"]
    .filter(Boolean).join(", ");
}

function mapsUrl(offer: ResolvedOffer, provider: "google" | "yandex"): string {
  const place = offer.mapLatitude !== null && offer.mapLongitude !== null
    ? `${offer.mapLatitude},${offer.mapLongitude}`
    : destination(offer);
  if (provider === "google") {
    return `https://www.google.com/maps/dir/?api=1&destination=${encodeURIComponent(place)}`;
  }
  return `https://yandex.com/maps/?rtext=~${encodeURIComponent(place)}&rtt=auto`;
}

function formatPrice(price: number, locale: string): string {
  return `${new Intl.NumberFormat(locale, { maximumFractionDigits: 2 }).format(price)} UZS`;
}

export default function PharmacyAvailability({ medicine, onClose }: Props) {
  const { t, lang } = useI18n();
  const [offers, setOffers] = useState<ResolvedOffer[]>([]);
  const [loading, setLoading] = useState(true);
  const [geocoding, setGeocoding] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [locationMessage, setLocationMessage] = useState<string | null>(null);
  const [location, setLocation] = useState<{ latitude: number; longitude: number } | null>(null);
  const [sortMode, setSortMode] = useState<SortMode>("PRICE");
  const [retryCount, setRetryCount] = useState(0);
  const [route, setRoute] = useState<RouteResult | null>(null);
  const [routeOrigin, setRouteOrigin] = useState<RoutePoint | null>(null);
  const [routeDestination, setRouteDestination] = useState<{
    id: string;
    name: string;
    point: RoutePoint;
    offer: ResolvedOffer;
  } | null>(null);
  const [travelMode, setTravelMode] = useState<TravelMode>("car");
  const [routeError, setRouteError] = useState<string | null>(null);
  const [routingId, setRoutingId] = useState<string | null>(null);

  useEffect(() => {
    const closeOnEscape = (event: KeyboardEvent) => {
      if (event.key === "Escape") onClose();
    };
    window.addEventListener("keydown", closeOnEscape);
    return () => window.removeEventListener("keydown", closeOnEscape);
  }, [onClose]);

  useEffect(() => {
    let active = true;
    async function load() {
      setLoading(true);
      setError(null);
      let currentLocation: { latitude: number; longitude: number } | null = null;
      if (navigator.geolocation) {
        try {
          currentLocation = await new Promise((resolve, reject) => {
            navigator.geolocation.getCurrentPosition(
              ({ coords }) => resolve({ latitude: coords.latitude, longitude: coords.longitude }),
              reject,
              { enableHighAccuracy: false, timeout: 8000, maximumAge: 300000 },
            );
          });
        } catch {
          if (active) setLocationMessage(t("pharmacyLocationUnavailable"));
        }
      } else {
        setLocationMessage(t("pharmacyLocationUnavailable"));
      }
      if (!active) return;
      setLocation(currentLocation);
      setSortMode(currentLocation ? "NEAREST" : "PRICE");

      try {
        const catalog = await api.pharmacyCatalog(
          medicine,
          currentLocation?.latitude,
          currentLocation?.longitude,
          60,
        );
        if (!active) return;
        const mapped: ResolvedOffer[] = catalog.map((offer) => ({
          ...offer,
          mapLatitude: offer.latitude ?? null,
          mapLongitude: offer.longitude ?? null,
          calculatedDistanceKm: offer.distanceKm ?? null,
        }));
        setOffers(mapped);
        setLoading(false);

        setGeocoding(true);
        for (let index = 0; index < mapped.length && index < 12; index += 1) {
          const offer = mapped[index];
          if (offer.priceType === "PUBLIC_STARTING_PRICE") continue;
          if (offer.mapLatitude !== null && offer.mapLongitude !== null) continue;
          const address = destination(offer);
          if (!offer.pharmacyAddress && !offer.pharmacyCity) continue;
          try {
            const results = await api.geocode(address);
            if (!active) return;
            const result = results[0];
            if (!result) continue;
            setOffers((current) => current.map((item) => item.source === offer.source
              && item.sourceProductId === offer.sourceProductId
              && item.pharmacyName === offer.pharmacyName
              && item.pharmacyAddress === offer.pharmacyAddress
              ? {
                ...item,
                mapLatitude: result.latitude,
                mapLongitude: result.longitude,
                calculatedDistanceKm: currentLocation
                  ? haversineKm(currentLocation.latitude, currentLocation.longitude,
                    result.latitude, result.longitude)
                  : item.calculatedDistanceKm,
              }
              : item));
          } catch {
            if (active) setLocationMessage(t("pharmacyMapPartial"));
          }
        }
      } catch (requestError: unknown) {
        if (active) {
          const message = typeof requestError === "object" && requestError !== null
            && "message" in requestError && typeof requestError.message === "string"
            ? requestError.message : t("requestFailed");
          setError(message);
        }
      } finally {
        if (active) {
          setLoading(false);
          setGeocoding(false);
        }
      }
    }

    void load();
    return () => { active = false; };
  }, [medicine, retryCount, t]);

  const orderedOffers = useMemo(() => [...offers].sort((a, b) => {
    if (sortMode === "NEAREST" && location) {
      const byDistance = (a.calculatedDistanceKm ?? Number.POSITIVE_INFINITY)
        - (b.calculatedDistanceKm ?? Number.POSITIVE_INFINITY);
      if (Number.isFinite(byDistance) && byDistance !== 0) return byDistance;
    }
    return a.price - b.price;
  }), [offers, sortMode, location]);
  const pharmacyOffers = orderedOffers.filter((offer) => offer.priceType === "PHARMACY_OFFER");
  const referencePrices = orderedOffers.filter((offer) => offer.priceType === "PUBLIC_STARTING_PRICE");
  const cheapest = pharmacyOffers.reduce<ResolvedOffer | null>(
    (best, offer) => !best || offer.price < best.price ? offer : best, null);
  const closest = location ? pharmacyOffers.reduce<ResolvedOffer | null>(
    (best, offer) => offer.calculatedDistanceKm !== null
      && (!best || offer.calculatedDistanceKm < (best.calculatedDistanceKm ?? Number.POSITIVE_INFINITY))
      ? offer : best, null) : null;
  const mappedOffers = pharmacyOffers.filter((offer) => offer.mapLatitude !== null && offer.mapLongitude !== null);
  const canSortByDistance = Boolean(location && pharmacyOffers.some((offer) => offer.calculatedDistanceKm !== null));
  const mapCenter = closest
    ? [closest.mapLatitude!, closest.mapLongitude!] as [number, number]
    : mappedOffers.length
      ? [mappedOffers[0].mapLatitude!, mappedOffers[0].mapLongitude!] as [number, number]
      : null;
  const markers: MapMarker[] = mappedOffers.map((offer) => ({
    id: `${offer.source}-${offer.sourceProductId}-${offer.pharmacyName}`,
    lat: offer.mapLatitude!,
    lon: offer.mapLongitude!,
    label: offer.pharmacyName ?? t("pharmacyAvailabilityEyebrow"),
    color: "#0c8176",
    kind: "pharmacy",
    popup: <><strong>{offer.pharmacyName}</strong><br />{formatPrice(offer.price, lang)}</>,
  }));
  if (location) markers.push({
    id: "my-location",
    lat: location.latitude,
    lon: location.longitude,
    label: t("yourLocation"),
    color: "#0c8176",
    kind: "doctor" as const,
    isCurrentLocation: true,
    popup: t("yourLocation"),
  });
  const mapTarget = pharmacyOffers[0];

  async function showRoute(offer: ResolvedOffer, mode: TravelMode = "car") {
    if (routingId !== null) return;
    const id = `${offer.source}-${offer.sourceProductId}-${offer.pharmacyName}`;
    const isCurrentTarget = routeDestination?.id === id;
    setRoute(null);
    if (!isCurrentTarget) setRouteOrigin(null);
    setRouteError(null);
    if (!isCurrentTarget) setRouteDestination(null);
    setTravelMode(mode);
    setRoutingId(id);
    let origin: RoutePoint | null = location ? [location.latitude, location.longitude] : null;
    try {
      let routeOffer = offer;
      let destinationPoint: RoutePoint | null = offer.mapLatitude !== null && offer.mapLongitude !== null
        ? [offer.mapLatitude, offer.mapLongitude]
        : null;
      if (!destinationPoint) {
        const found = await api.geocode(destination(offer));
        if (!found[0]) throw new Error("No matching pharmacy location was found.");
        const geocodedPoint: RoutePoint = [found[0].latitude, found[0].longitude];
        destinationPoint = geocodedPoint;
        routeOffer = {
          ...offer,
          mapLatitude: geocodedPoint[0],
          mapLongitude: geocodedPoint[1],
        };
        setOffers((current) => current.map((item) => item.source === offer.source
          && item.sourceProductId === offer.sourceProductId
          && item.pharmacyName === offer.pharmacyName
          && item.pharmacyAddress === offer.pharmacyAddress
          ? { ...item, mapLatitude: geocodedPoint[0], mapLongitude: geocodedPoint[1] }
          : item));
      }
      if (!isCurrentTarget) setRouteOrigin(null);
      setRouteDestination({
        id,
        name: routeOffer.pharmacyName ?? t("pharmacyAvailabilityEyebrow"),
        point: destinationPoint,
        offer: routeOffer,
      });
      if (!origin && mode !== "transit") {
        origin = await getCurrentBrowserLocation();
        setLocation({ latitude: origin[0], longitude: origin[1] });
      }
      setRouteOrigin(origin);
      setRoute(origin ? await getRoute(origin, destinationPoint, mode) : null);
    } catch {
      setRouteError(origin ? t("routeFailed") : t("routeLocationUnavailable"));
    } finally {
      setRoutingId(null);
    }
  }

  function changeTravelMode(mode: TravelMode) {
    if (!routeDestination || routingId !== null) return;
    void showRoute(routeDestination.offer, mode);
  }

  return (
    <div className="pharmacy-dialog-backdrop" role="presentation" onMouseDown={(event) => {
      if (event.target === event.currentTarget) onClose();
    }}>
      <section className="pharmacy-dialog" role="dialog" aria-modal="true"
        aria-labelledby="pharmacy-dialog-title">
        <header className="pharmacy-dialog-header">
          <div>
            <p>{t("pharmacyAvailabilityEyebrow")}</p>
            <h2 id="pharmacy-dialog-title">{medicine}</h2>
          </div>
          <button type="button" className="pharmacy-dialog-close" onClick={onClose}
            aria-label={t("close")}><FiX aria-hidden="true" /></button>
        </header>
        <p className="pharmacy-dialog-note">{t("pharmacyAvailabilityNote")}</p>
        {locationMessage && <p className="pharmacy-location-note" role="status">{locationMessage}</p>}
        {pharmacyOffers.length > 0 && (
          <div className="pharmacy-sort" aria-label={t("pharmacySort")}>
            <button type="button" className={sortMode === "PRICE" || !canSortByDistance ? "active" : ""}
              onClick={() => setSortMode("PRICE")}>{t("lowestPrice")}</button>
            <button type="button" className={sortMode === "NEAREST" ? "active" : ""}
              disabled={!canSortByDistance} onClick={() => setSortMode("NEAREST")}>{t("nearestPharmacy")}</button>
          </div>
        )}
        {loading ? (
          <div className="pharmacy-availability-state" role="status">{t("pharmacyOffersLoading")}</div>
        ) : error ? (
          <div className="pharmacy-availability-state pharmacy-availability-error" role="alert">
            <p>{error}</p><button type="button" onClick={() => setRetryCount((count) => count + 1)}>{t("retry")}</button>
          </div>
        ) : orderedOffers.length === 0 ? (
          <div className="pharmacy-availability-state">
            <h3>{t("noPharmacyOffers")}</h3>
            <p>{t("noPharmacyOffersHint")}</p>
          </div>
        ) : (
          <div className="pharmacy-availability-results">
            {referencePrices.length > 0 && (
              <section className="pharmacy-reference-section" aria-label={t("publicStartingPrices")}>
                <h3>{t("publicStartingPrices")}</h3>
                <p>{t("publicStartingPriceNote")}</p>
                <ul className="pharmacy-reference-list">
                  {referencePrices.map((offer) => (
                    <li key={`${offer.source}-${offer.sourceProductId}`}>
                      <div>
                        <strong>{offer.name}</strong>
                        <span>{t("updated")} {new Date(offer.lastSeenAt).toLocaleString(lang)}</span>
                      </div>
                      <div>
                        <strong>{t("fromPrice")} {formatPrice(offer.price, lang)}</strong>
                        <a href={offer.productUrl} target="_blank" rel="noopener noreferrer">
                          {t("viewOnOsonApteka")}
                        </a>
                      </div>
                    </li>
                  ))}
                </ul>
              </section>
            )}
            {pharmacyOffers.length > 0 && (
              <div className="pharmacy-dialog-content">
                <section className="pharmacy-map-panel" aria-label={t("pharmacyMap")}>
                  {mapCenter ? (
                    <MapView center={mapCenter} markers={markers} route={route?.points ?? null} />
                  ) : (
                    <iframe
                      title={t("pharmacyMap")}
                      loading="lazy"
                      referrerPolicy="no-referrer"
                      src={`https://maps.google.com/maps?q=${encodeURIComponent(mapTarget ? destination(mapTarget) : medicine)}&output=embed`}
                    />
                  )}
                  {geocoding && <p className="pharmacy-map-status" role="status">{t("locatingPharmacies")}</p>}
                  {routeError && <p className="pharmacy-map-status pharmacy-route-error" role="alert">{routeError}</p>}
                  {!mappedOffers.length && (
                    <p className="pharmacy-map-status">{t("pharmacyMapSearchFallback")}</p>
                  )}
                </section>
                {routeDestination && (
                  <RoutePlanner
                    destinationName={routeDestination.name}
                    destination={routeDestination.point}
                    origin={routeOrigin}
                    mode={travelMode}
                    route={route}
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
                <ol className="pharmacy-offer-list">
                  {pharmacyOffers.map((offer) => {
                    const isCheapest = cheapest?.sourceProductId === offer.sourceProductId
                      && cheapest.pharmacyName === offer.pharmacyName;
                    const isClosest = closest?.sourceProductId === offer.sourceProductId
                      && closest.pharmacyName === offer.pharmacyName;
                    return (
                      <li key={`${offer.source}-${offer.sourceProductId}-${offer.pharmacyName}-${offer.pharmacyAddress}`}>
                        <div className="pharmacy-offer-price">
                          <strong>{formatPrice(offer.price, lang)}</strong>
                          {isCheapest && <span className="pharmacy-offer-badge">{t("lowestPrice")}</span>}
                          {isClosest && <span className="pharmacy-offer-badge pharmacy-offer-badge-near">
                            {offer.calculatedDistanceKm?.toFixed(1)} km · {t("nearestPharmacy")}
                          </span>}
                        </div>
                        <div className="pharmacy-offer-details">
                          <h3>{offer.pharmacyName}</h3>
                          <p><FiMapPin aria-hidden="true" />
                            {[offer.pharmacyAddress, offer.pharmacyCity].filter(Boolean).join(", ") || t("addressUnavailable")}
                          </p>
                          {offer.openingHours && <p><FiClock aria-hidden="true" />{offer.openingHours}</p>}
                          <div className="pharmacy-offer-actions">
                            <a href={mapsUrl(offer, "google")} target="_blank" rel="noopener noreferrer">
                              <FiNavigation aria-hidden="true" />Google Maps
                            </a>
                            <a href={mapsUrl(offer, "yandex")} target="_blank" rel="noopener noreferrer">
                              <FiNavigation aria-hidden="true" />Yandex Maps
                            </a>
                            <button
                              type="button"
                              className="pharmacy-route-action"
                              onClick={() => { void showRoute(offer); }}
                              disabled={routingId !== null}
                            >
                              <FiNavigation aria-hidden="true" />
                              {routingId === `${offer.source}-${offer.sourceProductId}-${offer.pharmacyName}`
                                ? t("routeLoading") : t("route")}
                            </button>
                            <span>{t("updated")} {new Date(offer.lastSeenAt).toLocaleString(lang)}</span>
                          </div>
                        </div>
                      </li>
                    );
                  })}
                </ol>
              </div>
            )}
          </div>
        )}
      </section>
    </div>
  );
}
