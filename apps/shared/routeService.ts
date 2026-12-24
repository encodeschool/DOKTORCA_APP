export type RoutePoint = [latitude: number, longitude: number];

interface ValhallaLeg {
  shape?: unknown;
}

interface ValhallaResponse {
  trip?: {
    legs?: ValhallaLeg[];
  };
  error?: string;
  status_message?: string;
}

function isValhallaResponse(value: unknown): value is ValhallaResponse {
  return typeof value === "object" && value !== null;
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

export async function getShortestRoute(
  origin: RoutePoint,
  destination: RoutePoint,
): Promise<RoutePoint[]> {
  const request = {
    locations: [
      { lat: origin[0], lon: origin[1] },
      { lat: destination[0], lon: destination[1] },
    ],
    costing: "auto",
    costing_options: { auto: { shortest: 1 } },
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
  return decodePolyline6(shape);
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
