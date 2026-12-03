import { Link } from "react-router-dom";
import { useI18n } from "../i18n";
import { NearbyDoctor } from "../services/api";

export default function DoctorCard({ doctor }: { doctor: NearbyDoctor }) {
  const { t } = useI18n();
  return (
    <div className="card">
      <h3 style={{ margin: 0 }}>{doctor.fullName}</h3>
      <p className="muted">{doctor.specialization} · {doctor.clinicName}</p>
      <p>⭐ {doctor.rating} · {doctor.distanceKm.toFixed(1)} km</p>
      <div className="row" style={{ justifyContent: "space-between" }}>
        <strong>{doctor.consultationPrice.toLocaleString()} UZS</strong>
        <Link className="btn" to={`/doctors/${doctor.id}`}>{t("book")}</Link>
      </div>
    </div>
  );
}
