import { ReactNode } from "react";
import { useI18n } from "../i18n";

interface Props {
  children: ReactNode;
  className?: string;
}

export default function AuthShell({ children, className = "" }: Props) {
  const { t } = useI18n();

  return (
    <main className={`auth-shell ${className}`.trim()}>
      <section className="auth-brand-panel" aria-label="Salomat">
        <div className="auth-brand-lockup">
          <img src="/salomat-mark.png" alt="" />
          <span>Salomat</span>
        </div>
        <div className="auth-brand-copy">
          <p className="auth-brand-eyebrow">{t("authBrandEyebrow")}</p>
          <h2>{t("authBrandHeadline")}</h2>
          <p>{t("authBrandDescription")}</p>
          <div className="auth-brand-footnote">
            <span className="auth-footnote-mark" aria-hidden="true">+</span>
            <span>{t("authBrandFootnote")}</span>
          </div>
        </div>
        <div className="auth-brand-visual" aria-hidden="true">
          <span className="auth-orbit auth-orbit-one" />
          <span className="auth-orbit auth-orbit-two" />
          <span className="auth-visual-spark auth-spark-one" />
          <span className="auth-visual-spark auth-spark-two" />
          <div className="auth-visual-card">
            <img src="/salomat-mark.png" alt="" />
            <div className="auth-visual-lines"><span /><span /><span /></div>
            <span className="auth-visual-pulse" />
          </div>
        </div>
      </section>
      <section className="auth-form-panel">
        {children}
      </section>
    </main>
  );
}
