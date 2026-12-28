import { useEffect, useState } from "react";
import { useI18n } from "../i18n";
import { api, AppNotification, NOTIFICATIONS_UPDATED_EVENT } from "../services/api";

function messageOf(error: unknown, fallback: string): string {
  return typeof error === "object" && error !== null && "message" in error
    && typeof error.message === "string" ? error.message : fallback;
}

export default function NotificationsPage() {
  const { t, lang } = useI18n();
  const [items, setItems] = useState<AppNotification[]>([]);
  const [loading, setLoading] = useState(true);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [pushState, setPushState] = useState<"ready" | "busy" | "enabled" | "foreground">(
    localStorage.getItem("pushToken") ? "enabled"
      : localStorage.getItem("localNotificationsEnabled") ? "foreground" : "ready",
  );

  async function load() {
    setLoading(true);
    try {
      setItems(await api.notifications());
      setError(null);
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => { void load(); }, []);

  async function enableNotifications() {
    setPushState("busy");
    setError(null);
    try {
      if (!("Notification" in window)) {
        setError(t("pushNotificationsUnavailable"));
        setPushState("ready");
        return;
      }
      const permission = await Notification.requestPermission();
      if (permission !== "granted") {
        setError(t("pushPermissionDenied"));
        setPushState("ready");
        return;
      }
      const { enableRemotePush, remotePushConfigured } = await import("../services/push");
      const status = await api.pushStatus();
      if (remotePushConfigured() && status.configured) {
        await enableRemotePush();
        setPushState("enabled");
      } else {
        localStorage.setItem("localNotificationsEnabled", "true");
        setPushState("foreground");
      }
    } catch (requestError: unknown) {
      setPushState("ready");
      setError(messageOf(requestError, t("requestFailed")));
    }
  }

  async function markAsRead(notification: AppNotification) {
    setBusyId(notification.id);
    setError(null);
    try {
      await api.markNotificationRead(notification.id);
      setItems((current) => current.map((item) =>
        item.id === notification.id ? { ...item, read: true } : item));
      window.dispatchEvent(new Event(NOTIFICATIONS_UPDATED_EVENT));
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    } finally {
      setBusyId(null);
    }
  }

  return (
    <section className="notifications-page">
      <header className="notifications-heading">
        <div>
          <p className="page-eyebrow">{t("notifications")}</p>
          <h1>{t("notificationsTitle")}</h1>
          <p>{t("notificationsIntro")}</p>
        </div>
        {!loading && (
          <span className="notification-total">
            {items.filter((notification) => !notification.read).length} {t("unread")}
          </span>
        )}
        <div className="notification-push-controls">
          <button className="notification-read-button" type="button" disabled={pushState === "busy" || pushState === "enabled" || pushState === "foreground"}
            onClick={() => void enableNotifications()}>
            {pushState === "busy" ? t("loading") : pushState === "enabled"
              ? t("pushNotificationsEnabled") : pushState === "foreground"
                ? t("foregroundNotificationsEnabled") : t("enablePushNotifications")}
          </button>
          {pushState === "foreground" && <span role="status">{t("pushNotificationsUnavailable")}</span>}
        </div>
      </header>
      {error && (
        <div className="notification-error" role="alert">
          <span>{error}</span>
          <button className="notification-read-button" type="button" onClick={() => void load()}>
            {t("retry")}
          </button>
        </div>
      )}
      {loading ? (
        <p className="muted" role="status">{t("loadingNotifications")}</p>
      ) : error ? null : items.length === 0 ? (
        <div className="notifications-empty">
          <span className="notifications-empty-mark" aria-hidden="true">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round">
              <path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9Zm-8 12h4" />
            </svg>
          </span>
          <h2>{t("notificationsEmptyTitle")}</h2>
          <p>{t("notificationsEmptyText")}</p>
        </div>
      ) : (
        <div className="notifications-list">
          {items.map((notification) => (
            <article
              className={`card notification-card${notification.read ? " is-read" : ""}`}
              key={notification.id}
            >
              <div className="notification-card-heading">
                <strong>{notification.title}</strong>
                <time dateTime={notification.createdAt}>
                  {new Date(notification.createdAt).toLocaleString(lang, { dateStyle: "medium", timeStyle: "short" })}
                </time>
              </div>
              {notification.body && <p>{notification.body}</p>}
              {!notification.read && (
                <button className="notification-read-button" type="button"
                  disabled={busyId !== null}
                  onClick={() => void markAsRead(notification)}>
                  {busyId === notification.id ? t("saving") : t("markAsRead")}
                </button>
              )}
            </article>
          ))}
        </div>
      )}
    </section>
  );
}
