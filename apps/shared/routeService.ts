export type RoutePoint = [latitude: number, longitude: number];

interface ValhallaLeg {
  shape?: unknown;
  summary?: unknown;
}

interface ValhallaResponse {
  trip?: {
    summary?: unknown;
    legs?: ValhallaLeg[];
  };
  error?: string;
  status_message?: string;
}

export const TRAVEL_MODES = ["car", "walking", "transit", "bicycle"] as const;
export type TravelMode = (typeof TRAVEL_MODES)[number];

export interface RouteResult {
  points: RoutePoint[];
  distanceKm: number;
  durationSeconds: number;
}

function isValhallaResponse(value: unknown): value is ValhallaResponse {
  return typeof value === "object" && value !== null;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null;
}

function getRouteSummary(payload: ValhallaResponse): { distanceKm: number; durationSeconds: number } {
  const trip = payload.trip;
  const tripSummary = trip?.summary;
  const legSummaries = (trip?.legs ?? [])
    .map((leg) => leg.summary)
    .filter(isRecord);
  const summaries = isRecord(tripSummary)
    ? [tripSummary]
    : legSummaries;
  if (summaries.length === 0) {
    throw new Error("The routing service did not return an estimated duration.");
  }
  const parsed = summaries.map((summary) => {
    const length = summary.length;
    const time = summary.time;
    if (
      typeof length !== "number" || !Number.isFinite(length) || length < 0 ||
      typeof time !== "number" || !Number.isFinite(time) || time < 0
    ) {
      throw new Error("The routing service returned invalid route estimates.");
    }
    return { length, time };
  });
  return parsed.reduce(
    (total, summary) => ({
      distanceKm: total.distanceKm + summary.length,
      durationSeconds: total.durationSeconds + summary.time,
    }),
    { distanceKm: 0, durationSeconds: 0 },
  );
}

function decodePolyline6(encoded: string): RoutePoint[] {
  const points: RoutePoint[] = [];
  let index = 0;
  let latitude = 0;
  let longitude = 0;

  function readDelta(): number {
    let result = 0;
    let shift = 0;
    let byte: number;
    do {
      if (index >= encoded.length || shift > 30) {
        throw new Error("The routing service returned invalid route geometry.");
      }
      byte = encoded.charCodeAt(index++) - 63;
      if (byte < 0 || byte > 63) {
        throw new Error("The routing service returned invalid route geometry.");
      }
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);

    return (result & 1) ? ~(result >> 1) : result >> 1;
  }

  while (index < encoded.length) {
    latitude += readDelta();
    longitude += readDelta();
    points.push([latitude / 1e6, longitude / 1e6]);
  }

  if (points.length < 2) {
    throw new Error("The routing service returned an empty route.");
  }
  return points;
}

export async function getRoute(
  origin: RoutePoint,
  destination: RoutePoint,
  mode: TravelMode = "car",
): Promise<RouteResult | null> {
  // The public Valhalla endpoint has no transit graph; Maps handles transit.
  if (mode === "transit") return null;

  const costing: Record<Exclude<TravelMode, "transit">, string> = {
    car: "auto",
    walking: "pedestrian",
    bicycle: "bicycle",
  };
  const costingModel = costing[mode];
  const request = {
    locations: [
      { lat: origin[0], lon: origin[1] },
      { lat: destination[0], lon: destination[1] },
    ],
    costing: costingModel,
    units: "kilometers",
    shape_format: "polyline6",
  };
  const url = new URL("https://valhalla1.openstreetmap.de/route");
  url.searchParams.set("json", JSON.stringify(request));

  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`Routing service returned ${response.status}.`);
  }
  const payload: unknown = await response.json();
  if (!isValhallaResponse(payload)) {
    throw new Error("The routing service returned an invalid response.");
  }
  const shape = payload.trip?.legs?.[0]?.shape;
  if (typeof shape !== "string") {
    throw new Error(payload.status_message ?? payload.error ?? "No route was found.");
  }
  return {
    points: decodePolyline6(shape),
    ...getRouteSummary(payload),
  };
}

export async function getShortestRoute(
  origin: RoutePoint,
  destination: RoutePoint,
): Promise<RoutePoint[]> {
  const route = await getRoute(origin, destination);
  if (!route) throw new Error("Transit route estimates are unavailable.");
  return route.points;
}

export function createNavigationUrl(
  origin: RoutePoint | null,
  destination: RoutePoint,
  mode: TravelMode,
): string {
  const travelmode: Record<TravelMode, string> = {
    car: "driving",
    walking: "walking",
    transit: "transit",
    bicycle: "bicycling",
  };
  const params = new URLSearchParams({
    api: "1",
    destination: `${destination[0]},${destination[1]}`,
    travelmode: travelmode[mode],
    dir_action: "navigate",
  });
  if (origin) params.set("origin", `${origin[0]},${origin[1]}`);
  return `https://www.google.com/maps/dir/?${params.toString()}`;
}

export function getCurrentBrowserLocation(): Promise<RoutePoint> {
  if (!navigator.geolocation) {
    return Promise.reject(new Error("Location services are not supported."));
  }
  return new Promise((resolve, reject) => {
    navigator.geolocation.getCurrentPosition(
      ({ coords }) => resolve([coords.latitude, coords.longitude]),
      reject,
      { enableHighAccuracy: false, timeout: 10000, maximumAge: 300000 },
    );
  });
}
