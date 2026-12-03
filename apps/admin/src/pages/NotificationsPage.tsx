import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { useI18n } from "../i18n";
import { api, AppNotification } from "../services/api";

function messageOf(error: unknown, fallback: string): string {
  return typeof error === "object" && error !== null && "message" in error
    && typeof error.message === "string" ? error.message : fallback;
}

export default function NotificationsPage() {
  const { t } = useI18n();
  const [items, setItems] = useState<AppNotification[]>([]);
  const [error, setError] = useState<string | null>(null);

  async function load() {
    try {
      setItems(await api.notifications());
      setError(null);
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    }
  }

  useEffect(() => { void load(); }, []);

  async function markAsRead(id: string) {
    try {
      await api.markRead(id);
      setItems((current) => current.map((item) =>
        item.id === id ? { ...item, read: true } : item));
    } catch (requestError: unknown) {
      setError(messageOf(requestError, t("requestFailed")));
    }
  }

  return (
    <>
      <h1>{t("notifications")}</h1>
      {error && <p className="directory-message error" role="alert">{error}</p>}
      {items.length === 0 && !error && <p>{t("noData")}</p>}
      <div className="notifications-list">
        {items.map((notification) => (
          <article
            className={`card notification-card${notification.read ? " is-read" : ""}`}
            key={notification.id}
          >
            <div className="notification-card-heading">
              <strong>
                {notification.type === "DOCTOR_APPLICATION"
                  ? t("newDoctorApplication") : notification.title}
              </strong>
              <time dateTime={notification.createdAt}>
                {new Date(notification.createdAt).toLocaleString()}
              </time>
            </div>
            {notification.body && <p>{notification.body}</p>}
            <div className="notification-card-actions">
              {notification.type === "DOCTOR_APPLICATION" && (
                <Link className="notification-review-link" to="/directory">
                  {t("reviewApplications")}
                </Link>
              )}
              {!notification.read && (
                <button className="notification-read-button" type="button"
                  onClick={() => void markAsRead(notification.id)}>
                  {t("markAsRead")}
                </button>
              )}
            </div>
          </article>
        ))}
      </div>
    </>
  );
}
