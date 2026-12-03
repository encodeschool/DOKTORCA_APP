import { createContext, ReactNode, useContext, useState } from "react";
import en from "./en.json";
import ru from "./ru.json";
import uz from "./uz.json";

const dictionaries = { en, ru, uz } as const;
export type Lang = keyof typeof dictionaries;
type Key = keyof typeof en;

const I18nContext = createContext<{ lang: Lang; setLang: (l: Lang) => void; t: (k: Key) => string }>(
  null as never
);

/** Language can be switched at runtime; no reload needed. */
export function I18nProvider({ children }: { children: ReactNode }) {
  const [lang, setLang] = useState<Lang>((localStorage.getItem("lang") as Lang) || "en");
  const change = (l: Lang) => { localStorage.setItem("lang", l); setLang(l); };
  const t = (k: Key) => dictionaries[lang][k] ?? k;
  return <I18nContext.Provider value={{ lang, setLang: change, t }}>{children}</I18nContext.Provider>;
}

export const useI18n = () => useContext(I18nContext);
