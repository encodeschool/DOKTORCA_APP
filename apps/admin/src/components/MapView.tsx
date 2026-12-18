import { CircleMarker, MapContainer, Popup, TileLayer, useMap, useMapEvents } from "react-leaflet";
import { useEffect } from "react";

export interface MapMarker { id: string; lat: number; lon: number; label: string; color: string }
interface Props {
  center: [number, number];
  markers: MapMarker[];
  onMoved?: (lat: number, lon: number) => void;   // used by "Search this area"
  onSelect?: (lat: number, lon: number) => void;
  height?: number;
  fullHeight?: boolean;
}

function Recenter({ center }: { center: [number, number] }) {
  const map = useMap();
  useEffect(() => { map.setView(center); }, [center, map]);
  return null;
}

function MoveListener({ onMoved }: { onMoved?: Props["onMoved"] }) {
  useMapEvents({
    dragend: (e) => { const c = e.target.getCenter(); onMoved?.(c.lat, c.lng); },
    zoomend: (e) => { const c = e.target.getCenter(); onMoved?.(c.lat, c.lng); },
  });
  return null;
}

function SelectListener({ onSelect }: { onSelect?: Props["onSelect"] }) {
  useMapEvents({ click: (e) => onSelect?.(e.latlng.lat, e.latlng.lng) });
  return null;
}

/** OpenStreetMap map (Leaflet). To switch provider, change the TileLayer URL only. */
export default function MapView({ center, markers, onMoved, onSelect, height = 420, fullHeight = false }: Props) {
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
      <MoveListener onMoved={onMoved} />
      <SelectListener onSelect={onSelect} />
      {markers.map((m) => (
        <CircleMarker key={m.id} center={[m.lat, m.lon]} radius={10} pathOptions={{ color: "#fff", fillColor: m.color, fillOpacity: 1, weight: 3 }}>
          <Popup>{m.label}</Popup>
        </CircleMarker>
      ))}
    </MapContainer>
  );
}
