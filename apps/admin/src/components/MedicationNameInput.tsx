import { useEffect, useId, useState } from "react";
import { useI18n } from "../i18n";
import { api, PharmacyCatalogOffer } from "../services/api";

interface Props {
  label: string;
  value: string;
  required?: boolean;
  maxLength?: number;
  className?: string;
  onChange: (value: string) => void;
}

export default function MedicationNameInput({
  label,
  value,
  required = false,
  maxLength = 150,
  className,
  onChange,
}: Props) {
  const { t } = useI18n();
  const listId = useId();
  const [suggestions, setSuggestions] = useState<PharmacyCatalogOffer[]>([]);
  const [suggestionError, setSuggestionError] = useState(false);

  useEffect(() => {
    const query = value.trim();
    if (query.length < 2) {
      setSuggestions([]);
      setSuggestionError(false);
      return;
    }

    let active = true;
    const timer = window.setTimeout(() => {
      api.pharmacyCatalog(query)
        .then((offers) => {
          if (!active) return;
          const unique = new Map<string, PharmacyCatalogOffer>();
          offers.forEach((offer) => {
            const key = offer.name.trim().toLocaleLowerCase();
            if (key && !unique.has(key)) unique.set(key, offer);
          });
          setSuggestions([...unique.values()].slice(0, 8));
          setSuggestionError(false);
        })
        .catch(() => {
          if (active) {
            setSuggestions([]);
            setSuggestionError(true);
          }
        });
    }, 250);

    return () => {
      active = false;
      window.clearTimeout(timer);
    };
  }, [value]);

  return (
    <label className={`directory-field ${className ?? ""}`}>
      <span>{label}</span>
      <input
        required={required}
        maxLength={maxLength}
        list={listId}
        value={value}
        onChange={(event) => onChange(event.target.value)}
        placeholder={t("medicationNameHint")}
        autoComplete="off"
      />
      <datalist id={listId}>
        {suggestions.map((offer) => (
          <option key={`${offer.source}-${offer.sourceProductId}`} value={offer.name}
            label={offer.manufacturer ?? offer.source} />
        ))}
      </datalist>
      {suggestionError ? (
        <small className="medication-suggestion-error" role="status">{t("medicineSuggestionsUnavailable")}</small>
      ) : (
        <small className="medication-suggestion-hint">
          {suggestions.length > 0 ? t("medicineSuggestionsFound") : t("medicineAutocompleteHint")}
        </small>
      )}
    </label>
  );
}
