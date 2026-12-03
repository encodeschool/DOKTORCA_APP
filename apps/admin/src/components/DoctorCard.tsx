import { NearbyDoctor } from "../services/api";

export default function DoctorCard({ doctor }: { doctor: NearbyDoctor }) {
  return (
    <div className="card">
      <h3 style={{ margin: 0 }}>{doctor.fullName}</h3>
      <p style={{ color: "var(--muted)" }}>{doctor.specialization} · {doctor.clinicName}</p>
      <p>⭐ {doctor.rating} · {doctor.distanceKm.toFixed(1)} km</p>
      <strong>{doctor.consultationPrice.toLocaleString()} UZS</strong>
    </div>
  );
}
