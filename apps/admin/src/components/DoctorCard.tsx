import { NearbyDoctor } from "../services/api";
import { FiActivity, FiHome, FiMapPin, FiNavigation, FiStar, FiUser } from "react-icons/fi";
import { useI18n } from "../i18n";

export default function DoctorCard({
  doctor,
  onRoute,
  routeLoading = false,
  routeDisabled = false,
}: {
  doctor: NearbyDoctor;
  onRoute?: () => void;
  routeLoading?: boolean;
  routeDisabled?: boolean;
}) {
  const { t } = useI18n();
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
      <div className="admin-doctor-card-actions">
        <strong>{doctor.consultationPrice.toLocaleString()} UZS</strong>
        {onRoute && (
          <button type="button" className="btn secondary" onClick={onRoute} disabled={routeDisabled || routeLoading}>
            <FiNavigation aria-hidden="true" />{routeLoading ? t("routeLoading") : t("route")}
          </button>
        )}
      </div>
    </div>
  );
}
