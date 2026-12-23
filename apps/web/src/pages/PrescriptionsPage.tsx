import { useEffect, useState } from "react";
import { FiCalendar, FiClock, FiFileText, FiInfo, FiPackage, FiShoppingBag } from "react-icons/fi";
import { useI18n } from "../i18n";
import { api, Prescription } from "../services/api";
import PharmacyAvailability from "../components/PharmacyAvailability";

export default function PrescriptionsPage() {
  const { t } = useI18n();
  const [items, setItems] = useState<Prescription[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [buyingMedicine, setBuyingMedicine] = useState<string | null>(null);

  useEffect(() => {
    api.prescriptions()
      .then(setItems)
      .catch((requestError: { message: string }) => setError(requestError.message))
      .finally(() => setLoading(false));
  }, []);

  const medicineCount = items.reduce((total, prescription) => total + prescription.items.length, 0);

  return (
    <div className="records-page prescriptions-page">
      <header className="records-heading">
        <div>
          <span className="records-heading-icon"><FiFileText aria-hidden="true" /></span>
          <h1>{t("prescriptions")}</h1>
          <p>{t("prescriptionsIntro")}</p>
        </div>
        {!loading && items.length > 0 && (
          <div className="records-summary">
            <strong>{items.length}</strong>
            <span>{t("prescriptionRecords")}</span>
            <strong>{medicineCount}</strong>
            <span>{t("medications")}</span>
          </div>
        )}
      </header>
      {error && <p className="error" role="alert">{error}</p>}
      {loading ? (
        <div className="records-loading"><span /><p>{t("loading")}</p></div>
      ) : items.length === 0 ? (
        <section className="records-empty">
          <span><FiPackage aria-hidden="true" /></span>
          <h2>{t("prescriptionsEmptyTitle")}</h2>
          <p>{t("prescriptionsEmptyText")}</p>
        </section>
      ) : (
        <div className="prescription-list">
          {items.map((prescription) => (
            <article className="prescription-record" key={prescription.id}>
              <header className="prescription-record-heading">
                <span className="prescription-record-icon"><FiCalendar aria-hidden="true" /></span>
                <div>
                  <span>{t("prescriptionDate")}</span>
                  <strong>{new Date(prescription.issuedAt).toLocaleDateString()}</strong>
                </div>
                <span className="prescription-count">{prescription.items.length} {t("medications")}</span>
              </header>
              <div className="prescription-medicines">
                {prescription.items.map((item, index) => (
                  <section className="prescription-medicine" key={`${prescription.id}-${index}`}>
                    <span className="prescription-medicine-icon"><FiPackage aria-hidden="true" /></span>
                    <div className="prescription-medicine-content">
                      <div className="prescription-medicine-title">
                        <h2>{item.name}</h2>
                        {item.dose && <span>{item.dose}</span>}
                      </div>
                      <div className="prescription-medicine-meta">
                        {item.frequency && <span><FiClock aria-hidden="true" />{item.frequency}</span>}
                        {item.duration && <span><FiCalendar aria-hidden="true" />{item.duration}</span>}
                      </div>
                      {item.instructions && (
                        <p><FiInfo aria-hidden="true" />{item.instructions}</p>
                      )}
                      <button className="prescription-buy-button" type="button"
                        onClick={() => setBuyingMedicine(item.name)}>
                        <FiShoppingBag aria-hidden="true" />{t("findPharmacy")}
                      </button>
                    </div>
                  </section>
                ))}
              </div>
            </article>
          ))}
        </div>
      )}
      {buyingMedicine && (
        <PharmacyAvailability medicine={buyingMedicine} onClose={() => setBuyingMedicine(null)} />
      )}
    </div>
  );
}
