import { ReactNode, useState } from "react";
import { FiActivity, FiBriefcase, FiHome, FiPlusSquare, FiUser } from "react-icons/fi";
import { MapMarkerKind } from "../../../shared/mapMarkerKinds";

const ICONS = {
  doctor: FiUser,
  clinic: FiHome,
  hospital: FiPlusSquare,
  laboratory: FiActivity,
  pharmacy: FiBriefcase,
};

interface Props {
  kind: MapMarkerKind;
  title: string;
  subtitle?: string;
  imageUrl?: string;
  details?: ReactNode;
  footer?: ReactNode;
}

export default function MapPopupCard({ kind, title, subtitle, imageUrl, details, footer }: Props) {
  const [imageFailed, setImageFailed] = useState(false);
  const Icon = ICONS[kind];
  const showImage = Boolean(imageUrl) && !imageFailed;

  return (
    <article className="map-popup-card">
      <div className="map-popup-media">
        {showImage ? (
          <img src={imageUrl} alt="" onError={() => setImageFailed(true)} />
        ) : (
          <span className="map-popup-fallback" aria-hidden="true"><Icon /></span>
        )}
      </div>
      <div className="map-popup-content">
        <h3>{title}</h3>
        {subtitle && <p className="map-popup-subtitle">{subtitle}</p>}
        {details && <div className="map-popup-details">{details}</div>}
        {footer && <div className="map-popup-footer">{footer}</div>}
      </div>
    </article>
  );
}
