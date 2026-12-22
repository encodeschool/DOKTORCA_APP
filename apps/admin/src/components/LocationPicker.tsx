import { useMemo, useState } from "react";
import { useI18n } from "../i18n";
import MapView, { MapMarker } from "./MapView";

interface Props {
  latitude: string;
  longitude: string;
  onChange: (latitude: string, longitude: string) => void;
}

const DEFAULT_CENTER: [number, number] = [41.3111, 69.2797];

function parseCoordinate(value: string, min: number, max: number): number | null {
  if (!value.trim()) return null;
  const parsed = Number(value);
  return Number.isFinite(parsed) && parsed >= min && parsed <= max ? parsed : null;
}

export default function LocationPicker({ latitude, longitude, onChange }: Props) {
  const { t } = useI18n();
  const [mapOpen, setMapOpen] = useState(false);
  const [locating, setLocating] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const latitudeValue = parseCoordinate(latitude, -90, 90);
  const longitudeValue = parseCoordinate(longitude, -180, 180);
  const center = useMemo<[number, number]>(
    () => latitudeValue === null || longitudeValue === null
      ? DEFAULT_CENTER
      : [latitudeValue, longitudeValue],
    [latitudeValue, longitudeValue],
  );
  const markers: MapMarker[] = latitudeValue !== null && longitudeValue !== null
    ? [{ id: "selected-location", lat: latitudeValue, lon: longitudeValue, label: t("selectedLocation"), color: "#0c8176", kind: "clinic" as const }]
    : [];

  function selectLocation(lat: number, lon: number) {
    onChange(lat.toFixed(6), lon.toFixed(6));
    setError(null);
  }

  function useDeviceLocation() {
    setError(null);
    if (!navigator.geolocation) {
      setError(t("geolocationUnsupported"));
      return;
    }

    setLocating(true);
    navigator.geolocation.getCurrentPosition(
      (position) => {
        selectLocation(position.coords.latitude, position.coords.longitude);
        setMapOpen(true);
        setLocating(false);
      },
      (positionError) => {
        if (positionError.code === GeolocationPositionError.PERMISSION_DENIED) {
          setError(t("locationPermissionDenied"));
        } else if (positionError.code === GeolocationPositionError.POSITION_UNAVAILABLE) {
          setError(t("locationUnavailable"));
        } else if (positionError.code === GeolocationPositionError.TIMEOUT) {
          setError(t("locationTimeout"));
        } else {
          setError(t("locationError"));
        }
        setLocating(false);
      },
      { enableHighAccuracy: true, timeout: 15000, maximumAge: 60000 },
    );
  }

  return (
    <section className="location-picker" aria-label={t("location")}>
      <div className="location-picker-heading">
        <div>
          <h3>{t("location")}</h3>
          <p>{t("coordinateTip")}</p>
        </div>
        <div className="location-picker-actions">
          <button className="btn location-tool-btn" type="button" onClick={useDeviceLocation} disabled={locating}>
            {locating ? t("locating") : t("useDeviceLocation")}
          </button>
          <button className="btn location-tool-btn" type="button" onClick={() => setMapOpen((open) => !open)}>
            {mapOpen ? t("hideMap") : t("pickOnMap")}
          </button>
        </div>
      </div>
      <p className="location-picker-note">{t("currentLocationTip")}</p>
      <div className="location-picker-coordinates">
        <label className="directory-field">
          <span>{t("latitude")}</span>
          <input required type="number" min="-90" max="90" step="any" value={latitude}
            onChange={(event) => { onChange(event.target.value, longitude); setError(null); }} />
        </label>
        <label className="directory-field">
          <span>{t("longitude")}</span>
          <input required type="number" min="-180" max="180" step="any" value={longitude}
            onChange={(event) => { onChange(latitude, event.target.value); setError(null); }} />
        </label>
      </div>
      {error && <p className="location-picker-error" role="alert">{error}</p>}
      {mapOpen && (
        <div className="location-picker-map">
          <p>{t("mapPickerTip")}</p>
          <MapView center={center} markers={markers} onSelect={selectLocation} height={300} />
        </div>
      )}
    </section>
  );
}
