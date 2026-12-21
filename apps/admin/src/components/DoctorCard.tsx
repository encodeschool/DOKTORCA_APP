import { NearbyDoctor } from "../services/api";
import { FiActivity, FiHome, FiMapPin, FiStar, FiUser } from "react-icons/fi";

export default function DoctorCard({ doctor }: { doctor: NearbyDoctor }) {
  return (
    <div className="card">
      <h3 className="doctor-card-title"><FiUser aria-hidden="true" />{doctor.fullName}</h3>
      <p className="doctor-card-meta" style={{ color: "var(--muted)" }}>
        <span><FiActivity aria-hidden="true" />{doctor.specialization}</span>
        <span><FiHome aria-hidden="true" />{doctor.clinicName}</span>
      </p>
      <p className="doctor-card-rating">
        <span><FiStar aria-hidden="true" />{doctor.rating}</span>
        <span><FiMapPin aria-hidden="true" />{doctor.distanceKm.toFixed(1)} km</span>
      </p>
      <strong>{doctor.consultationPrice.toLocaleString()} UZS</strong>
    </div>
  );
}
