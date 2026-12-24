import { divIcon } from "leaflet";
import { MapContainer, Marker, Polyline, Popup, TileLayer, useMap, useMapEvents } from "react-leaflet";
import { ReactNode, useEffect } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { FiActivity, FiBriefcase, FiHome, FiPlusSquare, FiUser } from "react-icons/fi";
import { MapMarkerKind } from "../../../shared/mapMarkerKinds";
import { RoutePoint } from "../../../shared/routeService";

export interface MapMarker {
  id: string;
  lat: number;
  lon: number;
  label: string;
  color: string;
  kind: MapMarkerKind;
  isCurrentLocation?: boolean;
  popup?: ReactNode;
}
interface Props {
  center: [number, number];
  markers: MapMarker[];
  route?: RoutePoint[] | null;
  onMoved?: (lat: number, lon: number) => void;   // used by "Search this area"
  onSelect?: (lat: number, lon: number) => void;
  height?: number;
  fullHeight?: boolean;
}

const MARKER_ICONS = {
  doctor: FiUser,
  clinic: FiHome,
  hospital: FiPlusSquare,
  laboratory: FiActivity,
  pharmacy: FiBriefcase,
};

function markerIcon(kind: MapMarkerKind, color: string, isCurrentLocation = false) {
  const Icon = MARKER_ICONS[kind] ?? MARKER_ICONS.clinic;
  return divIcon({
    className: "map-marker-div-icon",
    html: renderToStaticMarkup(
      <span className={`map-marker-icon${isCurrentLocation ? " map-marker-icon-current" : ""}`} style={{ background: color }}>
        <Icon aria-hidden="true" />
      </span>
    ),
    iconSize: [44, 44],
    iconAnchor: [22, 44],
    popupAnchor: [0, -42],
  });
}

function Recenter({ center }: { center: [number, number] }) {
  const map = useMap();
  useEffect(() => { map.setView(center); }, [center, map]);
  return null;
}

function MoveListener({ onMoved, ignoreZoomEnd }: { onMoved?: Props["onMoved"]; ignoreZoomEnd?: boolean }) {
  useMapEvents({
    dragend: (e) => { const c = e.target.getCenter(); onMoved?.(c.lat, c.lng); },
    zoomend: (e) => {
      if (ignoreZoomEnd) return;
      const c = e.target.getCenter();
      onMoved?.(c.lat, c.lng);
    },
  });
  return null;
}

function SelectListener({ onSelect }: { onSelect?: Props["onSelect"] }) {
  useMapEvents({ click: (e) => onSelect?.(e.latlng.lat, e.latlng.lng) });
  return null;
}

function RouteLayer({ route }: { route?: RoutePoint[] | null }) {
  const map = useMap();
  useEffect(() => {
    if (route && route.length > 1) {
      map.fitBounds(route, { padding: [48, 48], maxZoom: 16 });
    }
  }, [map, route]);

  if (!route || route.length < 2) return null;
  return (
    <Polyline
      positions={route}
      pathOptions={{ color: "#0c8176", weight: 5, opacity: 0.88, lineCap: "round", lineJoin: "round" }}
    />
  );
}

/** OpenStreetMap map (Leaflet). To switch provider, change the TileLayer URL only. */
export default function MapView({ center, markers, route, onMoved, onSelect, height = 420, fullHeight = false }: Props) {
  return (
    <MapContainer
      center={center}
      zoom={13}
      className="leaflet-map"
      style={{ height: fullHeight ? "100%" : height, borderRadius: fullHeight ? 0 : 16 }}
    >
      <TileLayer
        url="https://tile.openstreetmap.org/{z}/{x}/{y}.png"
        attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
      />
      <Recenter center={center} />
      <MoveListener onMoved={onMoved} ignoreZoomEnd={Boolean(route)} />
      <SelectListener onSelect={onSelect} />
      <RouteLayer route={route} />
      {markers.map((m) => (
        <Marker key={m.id} position={[m.lat, m.lon]} icon={markerIcon(m.kind, m.color, m.isCurrentLocation)}>
          <Popup>{m.popup ?? m.label}</Popup>
        </Marker>
      ))}
    </MapContainer>
  );
}
