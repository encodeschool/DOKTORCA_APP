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
  const storedLang = localStorage.getItem("lang");
  const initialLang: Lang = storedLang && storedLang in dictionaries ? storedLang as Lang : "uz";
  const [lang, setLang] = useState<Lang>(initialLang);
  const change = (l: Lang) => { localStorage.setItem("lang", l); setLang(l); };
  const t = (k: Key) => dictionaries[lang][k] ?? k;
  return <I18nContext.Provider value={{ lang, setLang: change, t }}>{children}</I18nContext.Provider>;
}

export const useI18n = () => useContext(I18nContext);
