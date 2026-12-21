import { Link } from "react-router-dom";
import { FiActivity, FiCalendar, FiHome, FiMapPin, FiStar, FiUser } from "react-icons/fi";
import { useI18n } from "../i18n";
import { NearbyDoctor } from "../services/api";

export default function DoctorCard({ doctor }: { doctor: NearbyDoctor }) {
  const { t } = useI18n();
  return (
    <div className="card">
      <h3 className="doctor-card-title"><FiUser aria-hidden="true" />{doctor.fullName}</h3>
      <p className="muted doctor-card-meta">
        <span><FiActivity aria-hidden="true" />{doctor.specialization}</span>
        <span><FiHome aria-hidden="true" />{doctor.clinicName}</span>
      </p>
      <p className="doctor-card-rating">
        <span><FiStar aria-hidden="true" />{doctor.rating}</span>
        <span><FiMapPin aria-hidden="true" />{doctor.distanceKm.toFixed(1)} km</span>
      </p>
      <div className="row" style={{ justifyContent: "space-between" }}>
        <strong>{doctor.consultationPrice.toLocaleString()} UZS</strong>
        <Link className="btn" to={`/doctors/${doctor.id}`}><FiCalendar aria-hidden="true" />{t("book")}</Link>
      </div>
    </div>
  );
}
