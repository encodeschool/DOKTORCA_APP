import { useEffect, useState } from "react";
import { useI18n } from "../i18n";
import { api, Prescription } from "../services/api";

export default function PrescriptionsPage() {
  const { t } = useI18n();
  const [items, setItems] = useState<Prescription[]>([]);
  useEffect(() => { api.prescriptions().then(setItems).catch(() => setItems([])); }, []);
  return (
    <>
      <h1>{t("prescriptions")}</h1>
      {items.length === 0 && <p className="muted">{t("noData")}</p>}
      <div className="grid">
        {items.map((p) => (
          <div className="card" key={p.id}>
            <strong>{new Date(p.issuedAt).toLocaleDateString()}</strong>
            {p.items.map((i, n) => (
              <p key={n}>{i.name} {i.dose ?? ""}<br /><span className="muted">{i.frequency ?? ""} {i.duration ?? ""} {i.instructions ?? ""}</span></p>
            ))}
          </div>
        ))}
      </div>
    </>
  );
}
