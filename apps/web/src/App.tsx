import { useEffect, useRef, useState } from "react";
import { NavLink, Navigate, Route, Routes, useLocation } from "react-router-dom";
import { I18nProvider, Lang, useI18n } from "./i18n";
import AppointmentsPage from "./pages/AppointmentsPage";
import AuthPage from "./pages/AuthPage";
import DoctorPage from "./pages/DoctorPage";
import DoctorsPage from "./pages/DoctorsPage";
import FamilyPage from "./pages/FamilyPage";
import HomePage from "./pages/HomePage";
import MessagesPage from "./pages/MessagesPage";
import NotificationsPage from "./pages/NotificationsPage";
import PrescriptionsPage from "./pages/PrescriptionsPage";
import ProfilePage from "./pages/ProfilePage";
import TimelinePage from "./pages/TimelinePage";
import { api, NOTIFICATIONS_UPDATED_EVENT, session } from "./services/api";

type IconName = "home" | "doctors" | "appointments" | "family" | "timeline" | "prescriptions" | "messages" | "notifications" | "profile" | "account" | "more";

function Icon({ name }: { name: IconName }) {
  const common = {
    fill: "none",
    stroke: "currentColor",
    strokeWidth: 1.8,
    strokeLinecap: "round" as const,
    strokeLinejoin: "round" as const,
  };
  switch (name) {
    case "home":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="m3.5 10 8.5-6.5 8.5 6.5v9a1.5 1.5 0 0 1-1.5 1.5h-14A1.5 1.5 0 0 1 3.5 19v-9Z" /><path d="M9 20.5v-7h6v7" /></svg>;
    case "doctors":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="M6 4v5a4 4 0 0 0 8 0V4M4 4h4m4 0h4m-6 9v1a5 5 0 0 0 10 0v-1" /><circle cx="19" cy="11" r="2" /></svg>;
    case "appointments":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><rect x="3.5" y="5" width="17" height="16" rx="2" /><path d="M7.5 3v4m9-4v4M3.5 9.5h17m-12 4h3m-3 3h7" /></svg>;
    case "family":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><circle cx="9" cy="8" r="3" /><circle cx="17" cy="10" r="2.5" /><path d="M2.5 20a6.5 6.5 0 0 1 13 0m1-4a5 5 0 0 1 5 4" /></svg>;
    case "timeline":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="M7 4v16m0-14h11m-11 5h8m-8 5h11m-11 5h7" /><circle cx="7" cy="4" r="1.5" /><circle cx="7" cy="10" r="1.5" /><circle cx="7" cy="16" r="1.5" /></svg>;
    case "prescriptions":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="M6 3.5h9l4 4V20a1 1 0 0 1-1 1H6a2 2 0 0 1-2-2V5.5a2 2 0 0 1 2-2Z" /><path d="M14.5 3.5v5h5m-8 3v6m-3-3h6" /></svg>;
    case "notifications":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9Zm-8 12h4" /></svg>;
    case "messages":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="M20.5 11.5a8.5 8.5 0 0 1-8.8 8.5 9 9 0 0 1-3.8-.9L3 20l1.1-4.2a8.2 8.2 0 0 1-1-4.3A8.5 8.5 0 0 1 12 3a8.5 8.5 0 0 1 8.5 8.5Z" /><path d="M8 11.5h8m-8 3h5" /></svg>;
    case "profile":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><circle cx="12" cy="8" r="3.5" /><path d="M4.5 20a7.5 7.5 0 0 1 15 0" /></svg>;
    case "account":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="M10 17l5-5-5-5m5 5H3" /><path d="M12 3h7a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-7" /></svg>;
    case "more":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><circle cx="5" cy="12" r="1.5" /><circle cx="12" cy="12" r="1.5" /><circle cx="19" cy="12" r="1.5" /></svg>;
  }
}

/** Pages that need a login redirect to /login when there is no token. */
function Private({ children }: { children: JSX.Element }) {
  return session.isLoggedIn() ? children : <Navigate to="/login" replace />;
}

function Layout() {
  const { t, lang, setLang } = useI18n();
  const location = useLocation();
  const bottomNavRef = useRef<HTMLElement>(null);
  const isAuthPage = location.pathname === "/login";
  const isMapPage = location.pathname === "/doctors";
  const isPublicLanding = location.pathname === "/" && !session.isLoggedIn();
  const [loggedIn, setLoggedIn] = useState(session.isLoggedIn);
  const [unreadCount, setUnreadCount] = useState(0);
  const [notificationCountError, setNotificationCountError] = useState(false);
  const [moreOpen, setMoreOpen] = useState(false);

  useEffect(() => session.subscribe(() => setLoggedIn(session.isLoggedIn())), []);

  useEffect(() => {
    if (!loggedIn) return;
    let active = true;
    const controller = new AbortController();
    const connect = async () => {
      while (active) {
        try {
          await api.subscribeEvents(controller.signal, (event) => {
            if (event.type === "notification") {
              window.dispatchEvent(new Event(NOTIFICATIONS_UPDATED_EVENT));
              const notification = event.data as { id?: string; title?: string; body?: string | null };
              if ("Notification" in window && Notification.permission === "granted" && notification.title) {
                new Notification(notification.title, { body: notification.body ?? "" });
                navigator.vibrate?.([140, 70, 140]);
              }
            }
            if (event.type === "message") {
              window.dispatchEvent(new CustomEvent("salomat:message", { detail: event.data }));
            }
          });
        } catch (error) {
          if (!active || controller.signal.aborted || !session.isLoggedIn()) return;
          console.error("Live updates disconnected; retrying.", error);
        }
        if (active) await new Promise((resolve) => window.setTimeout(resolve, 1800));
      }
    };
    void connect();
    return () => { active = false; controller.abort(); };
  }, [loggedIn]);

  useEffect(() => {
    if (!loggedIn) {
      setUnreadCount(0);
      setNotificationCountError(false);
      return;
    }
    let active = true;
    const refreshCount = async () => {
      try {
        const result = await api.unreadNotificationCount();
        if (active) {
          setUnreadCount(result.count);
          setNotificationCountError(false);
        }
      } catch {
        if (active) setNotificationCountError(true);
      }
    };
    const refresh = () => { void refreshCount(); };
    refresh();
    const interval = window.setInterval(refresh, 60_000);
    window.addEventListener("focus", refresh);
    window.addEventListener(NOTIFICATIONS_UPDATED_EVENT, refresh);
    return () => {
      active = false;
      window.clearInterval(interval);
      window.removeEventListener("focus", refresh);
      window.removeEventListener(NOTIFICATIONS_UPDATED_EVENT, refresh);
    };
  }, [loggedIn]);

  const navItems = [
    { to: "/", label: t("navHome"), icon: "home" as const },
    { to: "/doctors", label: t("navDoctors"), icon: "doctors" as const },
    ...(loggedIn ? [
      { to: "/appointments", label: t("navAppointments"), icon: "appointments" as const },
      { to: "/messages", label: t("navMessages"), icon: "messages" as const },
      { to: "/family", label: t("navFamily"), icon: "family" as const },
      { to: "/timeline", label: t("navTimeline"), icon: "timeline" as const },
      { to: "/prescriptions", label: t("navPrescriptions"), icon: "prescriptions" as const },
    ] : []),
  ];
  const mobilePrimaryItems = navItems.filter((item) =>
    ["/", "/doctors", "/appointments", "/messages"].includes(item.to),
  );
  const mobileMoreItems = navItems.filter(
    (item) => !mobilePrimaryItems.some((primary) => primary.to === item.to),
  );
  const isMoreActive = mobileMoreItems.some((item) => item.to === location.pathname);

  useEffect(() => setMoreOpen(false), [location.pathname]);

  useEffect(() => {
    if (!moreOpen) return;
    const closeOnOutsideClick = (event: PointerEvent) => {
      if (event.target instanceof Node && !bottomNavRef.current?.contains(event.target)) {
        setMoreOpen(false);
      }
    };
    const closeOnEscape = (event: KeyboardEvent) => {
      if (event.key === "Escape") setMoreOpen(false);
    };
    document.addEventListener("pointerdown", closeOnOutsideClick);
    document.addEventListener("keydown", closeOnEscape);
    return () => {
      document.removeEventListener("pointerdown", closeOnOutsideClick);
      document.removeEventListener("keydown", closeOnEscape);
    };
  }, [moreOpen]);

  return (
    <>
      {!isAuthPage && (
        <header className="top">
          <div className="inner-box">
            <NavLink to="/" className="brand" aria-label={t("brand")}>
              <img className="brand-logo" src="/salomat-mark.png" alt="" />
              <span className="brand-name">{t("brand")}</span>
            </NavLink>
            <nav className="site-nav" aria-label={t("mainNavigation")}>
              {navItems.map((item) => (
                <NavLink to={item.to} end={item.to === "/"} key={item.to}>
                  {item.label}
                </NavLink>
              ))}
            </nav>
            <div className="site-tools">
              {loggedIn && (
                <NavLink to="/profile" className="site-profile-link" aria-label={t("profile")} title={t("profile")}>
                  <Icon name="profile" /><span>{t("profile")}</span>
                </NavLink>
              )}
              {loggedIn && (
                <NavLink
                  to="/notifications"
                  className={`site-notifications${unreadCount > 0 ? " has-unread" : ""}${notificationCountError ? " has-error" : ""}`}
                  aria-label={notificationCountError
                    ? `${t("notifications")}. ${t("notificationCountUnavailable")}`
                    : unreadCount > 0 ? `${t("notifications")}: ${unreadCount} ${t("unread")}` : t("notifications")}
                  title={notificationCountError ? t("notificationCountUnavailable") : t("notifications")}
                >
                  <Icon name="notifications" />
                  {unreadCount > 0 && (
                    <span className="site-notification-badge" aria-hidden="true">
                      {unreadCount > 99 ? "99+" : unreadCount}
                    </span>
                  )}
                </NavLink>
              )}
              <label className="language-picker">
                <span className="visually-hidden">{t("language")}</span>
                <select value={lang} onChange={(event) => setLang(event.target.value as Lang)} aria-label={t("language")}>
                  <option value="en">English</option>
                  <option value="ru">Русский</option>
                  <option value="uz">Özbek</option>
                </select>
              </label>
              {loggedIn ? (
                <NavLink to="/" className="site-auth-link" onClick={() => session.clear()} aria-label={t("logout")}>
                  <Icon name="account" /><span>{t("logout")}</span>
                </NavLink>
              ) : (
                <NavLink to="/login" className="site-auth-link" aria-label={t("login")}>
                  <Icon name="account" /><span>{t("login")}</span>
                </NavLink>
              )}
            </div>
          </div>
        </header>
      )}
      <main className={isAuthPage ? "auth-main" : isMapPage ? "doctor-map-main" : isPublicLanding ? "landing-main" : undefined}>
        <Routes>
          <Route path="/" element={<HomePage />} />
          <Route path="/doctors" element={<DoctorsPage />} />
          <Route path="/doctors/:id" element={<DoctorPage />} />
          <Route path="/login" element={loggedIn ? <Navigate to="/" replace /> : <AuthPage />} />
          <Route path="/appointments" element={<Private><AppointmentsPage /></Private>} />
          <Route path="/messages" element={<Private><MessagesPage /></Private>} />
          <Route path="/prescriptions" element={<Private><PrescriptionsPage /></Private>} />
          <Route path="/profile" element={<Private><ProfilePage /></Private>} />
          <Route path="/timeline" element={<Private><TimelinePage /></Private>} />
          <Route path="/family" element={<Private><FamilyPage /></Private>} />
          <Route path="/notifications" element={<Private><NotificationsPage /></Private>} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </main>
      {!isAuthPage && !isPublicLanding && (
        <nav
          ref={bottomNavRef}
          className={`site-bottom-nav${loggedIn ? "" : " site-bottom-nav-guest"}`}
          aria-label={t("mainNavigation")}
        >
          {mobilePrimaryItems.map((item) => (
            <NavLink to={item.to} end={item.to === "/"} key={item.to}>
              <Icon name={item.icon} />
              <span>{item.label}</span>
            </NavLink>
          ))}
          {mobileMoreItems.length > 0 && (
            <>
              <button
                type="button"
                className={`site-bottom-more${moreOpen || isMoreActive ? " active" : ""}`}
                aria-expanded={moreOpen}
                aria-haspopup="true"
                aria-controls="site-more-menu"
                onClick={() => setMoreOpen((open) => !open)}
              >
                <Icon name="more" />
                <span>{t("more")}</span>
              </button>
              {moreOpen && (
                <div className="site-more-menu" id="site-more-menu" role="group" aria-label={t("more")}>
                  {mobileMoreItems.map((item) => (
                    <NavLink
                      to={item.to}
                      end={item.to === "/"}
                      key={item.to}
                      onClick={() => setMoreOpen(false)}
                    >
                      <Icon name={item.icon} />
                      <span>{item.label}</span>
                    </NavLink>
                  ))}
                </div>
              )}
            </>
          )}
        </nav>
      )}
    </>
  );
}

export default function App() {
  useEffect(() => {
    const root = document.getElementById("root");
    const loader = document.getElementById("startup-loader");
    root?.removeAttribute("aria-hidden");
    root?.removeAttribute("inert");
    if (!loader) return;
    loader.classList.add("is-leaving");
    const timeout = window.setTimeout(() => loader.remove(), 220);
    return () => window.clearTimeout(timeout);
  }, []);

  return (
    <I18nProvider>
      <Layout />
    </I18nProvider>
  );
}
