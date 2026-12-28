import { getApps, initializeApp } from "firebase/app";
import { getMessaging, getToken, isSupported } from "firebase/messaging";
import { api } from "./api";

type FirebaseBrowserConfig = {
  apiKey: string;
  appId: string;
  messagingSenderId: string;
  projectId: string;
};

const configValue = import.meta.env.VITE_FIREBASE_CONFIG as string | undefined;
const vapidKey = import.meta.env.VITE_FIREBASE_VAPID_KEY as string | undefined;

export function remotePushConfigured(): boolean {
  if (!configValue || !vapidKey) return false;
  try {
    const config = JSON.parse(configValue) as Partial<FirebaseBrowserConfig>;
    return Boolean(config.apiKey && config.appId && config.messagingSenderId && config.projectId);
  } catch {
    return false;
  }
}

export async function enableRemotePush(): Promise<void> {
  if (!remotePushConfigured()) throw new Error("Remote notifications are not configured for this app.");
  if (!("serviceWorker" in navigator) || !(await isSupported())) {
    throw new Error("Push notifications are not supported by this browser.");
  }
  const permission = await Notification.requestPermission();
  if (permission !== "granted") throw new Error("Allow notifications in your browser settings.");
  const config = JSON.parse(configValue!) as FirebaseBrowserConfig;
  const app = getApps().find((item) => item.name === "salomat-admin")
    ?? initializeApp(config, "salomat-admin");
  const serviceWorker = await navigator.serviceWorker.register("/firebase-messaging-sw.js");
  const token = await getToken(getMessaging(app), { vapidKey, serviceWorkerRegistration: serviceWorker });
  if (!token) throw new Error("The browser did not provide a notification token.");
  await api.registerPushDevice(token);
}
