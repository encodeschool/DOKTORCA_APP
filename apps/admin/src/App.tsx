import { useEffect, useState } from "react";
import { NavLink, Navigate, Route, Routes, useLocation, useNavigate } from "react-router-dom";
import { I18nProvider, Lang, useI18n } from "./i18n";
import AppointmentsPage from "./pages/AppointmentsPage";
import DashboardPage from "./pages/DashboardPage";
import DirectoryPage from "./pages/DirectoryPage";
import DoctorInvitationPage from "./pages/DoctorInvitationPage";
import DoctorRegistrationPage from "./pages/DoctorRegistrationPage";
import LoginPage from "./pages/LoginPage";
import MapPage from "./pages/MapPage";
import MessagesPage from "./pages/MessagesPage";
import NotificationsPage from "./pages/NotificationsPage";
import PatientsPage from "./pages/PatientsPage";
import ProfilePage from "./pages/ProfilePage";
import { api, NOTIFICATIONS_UPDATED_EVENT, session } from "./services/api";

type IconName = "dashboard" | "directory" | "map" | "appointments" | "patients" | "messages" | "notifications" | "profile" | "logout";

function Icon({ name }: { name: IconName }) {
  const common = { fill: "none", stroke: "currentColor", strokeWidth: 1.8, strokeLinecap: "round" as const, strokeLinejoin: "round" as const };
  switch (name) {
    case "dashboard":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><rect x="3.5" y="3.5" width="7" height="7" rx="1.5" /><rect x="13.5" y="3.5" width="7" height="7" rx="1.5" /><rect x="3.5" y="13.5" width="7" height="7" rx="1.5" /><rect x="13.5" y="13.5" width="7" height="7" rx="1.5" /></svg>;
    case "directory":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="M5 4.5h14a1.5 1.5 0 0 1 1.5 1.5v13a1 1 0 0 1-1.5.9c-2.2-1.3-4.3-1.3-7 0-2.7-1.3-4.8-1.3-7 0a1 1 0 0 1-1.5-.9V6A1.5 1.5 0 0 1 5 4.5Z" /><path d="M12 6v13.8" /></svg>;
    case "map":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="m3.5 6 5.7-2.5 5.6 2.5L20.5 3v15l-5.7 2.5-5.6-2.5L3.5 21V6Z" /><path d="M9.2 3.8v14.3m5.6-12.1v14.2" /></svg>;
    case "appointments":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><rect x="3.5" y="5" width="17" height="16" rx="2" /><path d="M7.5 3v4m9-4v4M3.5 9.5h17m-12 4h3m-3 3h7" /></svg>;
    case "patients":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><circle cx="9" cy="8" r="3.5" /><path d="M2.8 20a6.2 6.2 0 0 1 12.4 0m3-8v6m-3-3h6" /></svg>;
    case "messages":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="M20.5 11.5a8.5 8.5 0 0 1-8.8 8.5 9 9 0 0 1-3.8-.9L3 20l1.1-4.2a8.2 8.2 0 0 1-1-4.3A8.5 8.5 0 0 1 12 3a8.5 8.5 0 0 1 8.5 8.5Z" /><path d="M8 11.5h8m-8 3h5" /></svg>;
    case "notifications":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9Zm-8 12h4" /></svg>;
    case "profile":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><circle cx="12" cy="8" r="3.5" /><path d="M4.5 20a7.5 7.5 0 0 1 15 0" /></svg>;
    case "logout":
      return <svg viewBox="0 0 24 24" aria-hidden="true" {...common}><path d="M10 17l5-5-5-5m5 5H3" /><path d="M12 3h7a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-7" /></svg>;
  }
}

/** Menu items depend on the role stored at login (the backend enforces access too). */
function Shell() {
  const { t, lang, setLang } = useI18n();
  const location = useLocation();
  const navigate = useNavigate();
  const isMapPage = location.pathname === "/map";
  const loggedIn = session.isLoggedIn();
  const [unreadCount, setUnreadCount] = useState(0);
  const [notificationCountError, setNotificationCountError] = useState(false);
  const role = session.role();
  const isAdmin = role === "ADMIN" || role === "SUPER_ADMIN";
  const isDoctor = role === "DOCTOR";

  useEffect(() => {
    if (!loggedIn) return;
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
              const notification = event.data as { title?: string; body?: string | null };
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
          if (!active || controller.signal.aborted) return;
          if (!session.isLoggedIn()) {
            navigate("/login", { replace: true });
            return;
          }
          console.error("Live updates disconnected; retrying.", error);
        }
        if (active) await new Promise((resolve) => window.setTimeout(resolve, 1800));
      }
    };
    void connect();
    return () => { active = false; controller.abort(); };
  }, [loggedIn, navigate]);

  if (!loggedIn) return <Navigate to="/login" replace />;
  const navItems: { to: string; label: string; icon: IconName }[] = [
    ...(isAdmin ? [
      { to: "/", label: t("dashboard"), icon: "dashboard" as const },
      { to: "/directory", label: t("directory"), icon: "directory" as const },
    ] : []),
    { to: "/map", label: t("map"), icon: "map" },
    ...(isDoctor ? [
      { to: "/appointments", label: t("appointments"), icon: "appointments" as const },
      { to: "/patients", label: t("patients"), icon: "patients" as const },
      { to: "/messages", label: t("messages"), icon: "messages" as const },
    ] : []),
  ];

  function signOut() {
    session.clear();
    navigate("/login", { replace: true });
  }

  return (
    <div className={`layout${isMapPage ? " layout-map" : ""}`}>
      <nav className="sidebar" aria-label="Main navigation">
        <div className="brand-lockup">
          <img className="brand-logo" src="/salomat-mark.png" alt="" />
          <span>Salomat</span>
        </div>
        <div className="sidebar-links">
          {navItems.map((item) => (
            <NavLink to={item.to} end={item.to === "/"} key={item.to}>
              <Icon name={item.icon} /><span>{item.label}</span>
            </NavLink>
          ))}
        </div>
      </nav>
      <div className="workspace">
        <header className="topbar">
          <div className="topbar-brand">
            <img className="brand-logo" src="/salomat-mark.png" alt="" />
            <span>Salomat</span>
          </div>
          <div className="topbar-actions">
            <NavLink
              to="/notifications"
              className={`topbar-notifications${unreadCount > 0 ? " has-unread" : ""}`}
              aria-label={notificationCountError
                ? `${t("notifications")}. ${t("notificationCountUnavailable")}`
                : unreadCount > 0 ? `${t("notifications")}: ${unreadCount} ${t("unread")}` : t("notifications")}
              title={notificationCountError ? t("notificationCountUnavailable") : t("notifications")}
            >
              <Icon name="notifications" />
              <span className="topbar-action-label">{t("notifications")}</span>
              {unreadCount > 0 && (
                <span className="notification-badge" aria-hidden="true">
                  {unreadCount > 99 ? "99+" : unreadCount}
                </span>
              )}
            </NavLink>
            <NavLink
              to="/profile"
              className={`topbar-profile${location.pathname === "/profile" ? " active" : ""}`}
              aria-label={t("profile")}
              title={t("profile")}
            >
              <Icon name="profile" /><span>{t("profile")}</span>
            </NavLink>
            <label className="language-picker">
              <span className="visually-hidden">{t("language")}</span>
              <select value={lang} onChange={(e) => setLang(e.target.value as Lang)} aria-label={t("language")}>
                <option value="en">English</option><option value="ru">Русский</option><option value="uz">Özbek</option>
              </select>
            </label>
            <button type="button" className="topbar-signout" onClick={signOut} aria-label={t("logout")}>
              <Icon name="logout" /><span>{t("logout")}</span>
            </button>
          </div>
        </header>
        <main className="content">
          <Routes>
            <Route path="/" element={isAdmin ? <DashboardPage /> : <Navigate to="/map" replace />} />
            <Route path="/directory" element={isAdmin ? <DirectoryPage /> : <Navigate to="/map" replace />} />
            <Route path="/map" element={<MapPage />} />
            <Route path="/appointments" element={<AppointmentsPage />} />
            <Route path="/patients" element={<PatientsPage />} />
            <Route path="/messages" element={<MessagesPage />} />
            <Route path="/notifications" element={<NotificationsPage />} />
            <Route path="/profile" element={<ProfilePage />} />
          </Routes>
        </main>
      </div>
      <nav className="mobile-bottom-nav" aria-label="Mobile navigation">
        {navItems.map((item) => (
          <NavLink to={item.to} end={item.to === "/"} key={item.to}>
            <Icon name={item.icon} /><span>{item.label}</span>
          </NavLink>
        ))}
      </nav>
    </div>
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
      <Routes>
        <Route path="/login" element={<LoginPage />} />
        <Route path="/doctor-signup" element={<DoctorRegistrationPage />} />
        <Route path="/doctor-invitation" element={<DoctorInvitationPage />} />
        <Route path="/*" element={<Shell />} />
      </Routes>
    </I18nProvider>
  );
}
