import { FiClock, FiLoader, FiNavigation } from "react-icons/fi";
import {
  createNavigationUrl,
  RoutePoint,
  RouteResult,
  TravelMode,
  TRAVEL_MODES,
} from "../../../shared/routeService";

interface Props {
  destinationName: string;
  destination: RoutePoint;
  origin: RoutePoint | null;
  mode: TravelMode;
  route: RouteResult | null;
  loading: boolean;
  labels: {
    title: string;
    mode: string;
    modes: Record<TravelMode, string>;
    estimatedTime: string;
    distance: string;
    minutes: string;
    start: string;
    transitFallback: string;
    estimateUnavailable: string;
    loading: string;
  };
  onModeChange: (mode: TravelMode) => void;
}

export default function RoutePlanner({
  destinationName,
  destination,
  origin,
  mode,
  route,
  loading,
  labels,
  onModeChange,
}: Props) {
  return (
    <section className="route-planner" aria-label={labels.title}>
      <h2>{labels.title}</h2>
      <p className="route-planner-destination">{destinationName}</p>
      <div className="route-planner-modes" role="group" aria-label={labels.mode}>
        {TRAVEL_MODES.map((value) => (
          <button
            type="button"
            key={value}
            className={value === mode ? "selected" : ""}
            aria-pressed={value === mode}
            disabled={loading}
            onClick={() => onModeChange(value)}
          >
            {labels.modes[value]}
          </button>
        ))}
      </div>
      {loading ? (
        <p className="route-planner-status" role="status">
          <FiLoader className="route-planner-spinner" aria-hidden="true" /> {labels.loading}
        </p>
      ) : route ? (
        <dl className="route-planner-estimate" aria-live="polite">
          <div>
            <dt><FiClock aria-hidden="true" />{labels.estimatedTime}</dt>
            <dd>~{Math.max(1, Math.round(route.durationSeconds / 60))} {labels.minutes}</dd>
          </div>
          <div>
            <dt>{labels.distance}</dt>
            <dd>{route.distanceKm.toFixed(1)} km</dd>
          </div>
        </dl>
      ) : mode === "transit" ? (
        <p className="route-planner-status">{labels.transitFallback}</p>
      ) : (
        <p className="route-planner-status">{labels.estimateUnavailable}</p>
      )}
      <a
        className="btn route-planner-start"
        href={createNavigationUrl(origin, destination, mode)}
        target="_blank"
        rel="noopener noreferrer"
      >
        <FiNavigation aria-hidden="true" />
        {labels.start}
      </a>
    </section>
  );
}
