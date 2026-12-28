const API_URL = import.meta.env.VITE_API_URL ??
  (import.meta.env.DEV ? "http://localhost:8080/api/v1" : "https://api-doktorcha.encode.uz/api/v1");

export interface ApiError { code: string; message: string; details: string[] }
export interface Tokens { accessToken: string; refreshToken: string; role: string }
export interface UserProfile { id: string; email: string; fullName: string; phoneNumber?: string | null; role: string }
export interface UpdateUserProfile { fullName: string }
export interface ChangePasswordRequest { currentPassword: string; newPassword: string }
export type RegistrationPurpose = "PATIENT" | "DOCTOR";
export interface SmsCodeChallenge { challengeId: string; expiresAt: string }
export interface SmsVerificationTicket { verificationToken: string }
export interface NearbyDoctor {
  id: number; fullName: string; specialization: string; clinicName: string;
  rating: number; consultationPrice: number; latitude: number; longitude: number; distanceKm: number;
  imageUrl?: string;
}
export interface DoctorProfile {
  id: number; fullName: string; specialization: string; clinicName: string; address?: string; rating: number;
  reviewsCount: number; experienceYears: number; consultationPrice: number; languages?: string; onlineAvailable: boolean;
}
export interface NearbyPlace {
  id: number; type: string; name: string; address?: string; phone?: string; openingHours?: string;
  website?: string; email?: string; imageUrl?: string; latitude: number; longitude: number; distanceKm: number;
}
export interface MapSummary {
  pharmacies: number;
  laboratories: number;
  clinics: number;
  hospitals: number;
  doctors: number;
  users: number;
}
export interface PharmacyCatalogOffer {
  source: string;
  sourceProductId: string;
  name: string;
  manufacturer?: string | null;
  imageUrl?: string | null;
  productUrl: string;
  price: number;
  currency: string;
  priceType: "PHARMACY_OFFER" | "PUBLIC_STARTING_PRICE";
  pharmacyName: string | null;
  pharmacyAddress?: string | null;
  pharmacyCity?: string | null;
  openingHours?: string | null;
  placeId?: number | null;
  latitude?: number | null;
  longitude?: number | null;
  distanceKm?: number | null;
  available: boolean;
  lastSeenAt: string;
}
export interface GeoResult { displayName: string; latitude: number; longitude: number }
export interface Review { id: string; rating: number; comment?: string }
export interface Appointment {
  id: string; doctorId: number; patientId: string; patientName: string;
  doctorName: string; clinicName: string; startsAt: string; type: string; status: string;
  memberId?: string | null; memberName?: string | null; memberRelation?: string | null;
}
export interface FamilyMember { id: string; fullName: string; relation: string; birthDate?: string }
export type WellnessMeasurementType = "HEIGHT" | "WEIGHT" | "STEP_COUNT" | "WATER_ML";
export interface HealthPoint { at: string; value: number }
export interface GrowthResponse {
  series: Partial<Record<"HEIGHT" | "WEIGHT", HealthPoint[]>>;
  latestBmi: number | null;
}
export interface Prescription { id: string; issuedAt: string; items: { name: string; dose?: string; frequency?: string; duration?: string; instructions?: string }[] }
export interface JourneyStep { title: string; subtitle: string; state: "DONE" | "CURRENT" | "TODO" }
export interface AppNotification { id: string; type: string; title: string; body?: string | null; read: boolean; createdAt: string }
export interface ChatPeer { id: string; fullName: string }
export interface ChatMessage {
  id: string; senderId: string; recipientId: string; body: string; read: boolean;
  mediaUrl?: string | null; mediaType?: string | null; mediaName?: string | null;
  mediaSize?: number | null; sentAt: string;
}
export interface TimelineEvent {
  id: string; memberId: string | null; type: string; title: string; details?: string; occurredAt: string;
}

const SESSION_CHANGE_EVENT = "salomat:session-change";
export const NOTIFICATIONS_UPDATED_EVENT = "salomat:notifications-updated";

export const session = {
  isLoggedIn: () => !!localStorage.getItem("accessToken"),
  save: (t: Tokens) => {
    localStorage.setItem("accessToken", t.accessToken);
    localStorage.setItem("refreshToken", t.refreshToken);
    window.dispatchEvent(new Event(SESSION_CHANGE_EVENT));
  },
  clear: () => {
    const token = localStorage.getItem("pushToken");
    const accessToken = localStorage.getItem("accessToken");
    if (token && accessToken) {
      void fetch(`${API_URL}/notifications/devices`, {
        method: "DELETE",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${accessToken}` },
        body: JSON.stringify({ token, platform: "WEB" }),
      }).catch((error: unknown) => console.error("Could not remove push registration.", error));
    }
    localStorage.removeItem("pushToken");
    localStorage.removeItem("accessToken");
    localStorage.removeItem("refreshToken");
    window.dispatchEvent(new Event(SESSION_CHANGE_EVENT));
  },
  subscribe: (listener: () => void) => {
    window.addEventListener(SESSION_CHANGE_EVENT, listener);
    window.addEventListener("storage", listener);
    return () => {
      window.removeEventListener(SESSION_CHANGE_EVENT, listener);
      window.removeEventListener("storage", listener);
    };
  },
};

async function refreshTokens(): Promise<boolean> {
  const refreshToken = localStorage.getItem("refreshToken");
  if (!refreshToken) {
    session.clear();
    return false;
  }
  const res = await fetch(`${API_URL}/auth/refresh`, {
    method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ refreshToken }),
  });
  if (!res.ok) { session.clear(); return false; }
  session.save(await res.json());
  return true;
}

/** The only place that talks to the backend. Refreshes the token once when it has expired. */
async function request<T>(path: string, init: RequestInit = {}, retry = true): Promise<T> {
  const isAuthRequest = path.startsWith("/auth/");
  const token = isAuthRequest ? null : localStorage.getItem("accessToken");
  const headers = new Headers(init.headers);
  if (!(init.body instanceof FormData) && !headers.has("Content-Type")) {
    headers.set("Content-Type", "application/json");
  }
  if (token) headers.set("Authorization", `Bearer ${token}`);
  const res = await fetch(`${API_URL}${path}`, {
    ...init,
    headers,
  });
  if (res.status === 401 && retry && !isAuthRequest && (await refreshTokens())) return request<T>(path, init, false);
  if (!res.ok) {
    const err: ApiError = await res.json().catch(() => ({ code: "NETWORK", message: "Request failed", details: [] }));
    throw err;
  }
  return res.status === 204 ? (undefined as T) : res.json();
}
const get = <T,>(path: string) => request<T>(path);
const post = <T,>(path: string, body?: unknown) => request<T>(path, { method: "POST", body: body ? JSON.stringify(body) : undefined });
const put = <T,>(path: string, body: unknown) => request<T>(path, { method: "PUT", body: JSON.stringify(body) });

async function requestBlob(path: string, retry = true): Promise<Blob> {
  const token = localStorage.getItem("accessToken");
  const res = await fetch(`${API_URL}${path}`, {
    headers: token ? { Authorization: `Bearer ${token}` } : {},
  });
  if (res.status === 401 && retry && (await refreshTokens())) return requestBlob(path, false);
  if (!res.ok) {
    const err: ApiError = await res.json().catch(() => ({ code: "NETWORK", message: "Request failed", details: [] }));
    throw err;
  }
  return res.blob();
}

export interface RealtimeEvent { type: string; data: unknown }
async function consumeEvents(
  signal: AbortSignal,
  onEvent: (event: RealtimeEvent) => void,
  retryAuth = true,
): Promise<void> {
  const token = localStorage.getItem("accessToken");
  if (!token) {
    session.clear();
    throw new Error("Realtime authentication required.");
  }
  const res = await fetch(`${API_URL}/events`, {
    headers: { Accept: "text/event-stream", Authorization: `Bearer ${token}` },
    signal,
  });
  if (res.status === 401) {
    if (signal.aborted) return;
    if (retryAuth && await refreshTokens()) return consumeEvents(signal, onEvent, false);
    session.clear();
    throw new Error("Realtime authentication failed. Please sign in again.");
  }
  if (!res.ok || !res.body) throw new Error(`Realtime connection failed (${res.status})`);
  const reader = res.body.getReader();
  const decoder = new TextDecoder();
  let buffer = "";
  let eventType = "message";
  let dataLines: string[] = [];
  const dispatch = () => {
    if (dataLines.length) {
      const raw = dataLines.join("\n");
      try {
        onEvent({ type: eventType, data: JSON.parse(raw) as unknown });
      } catch {
        onEvent({ type: eventType, data: raw });
      }
    }
    eventType = "message";
    dataLines = [];
  };
  while (!signal.aborted) {
    const { done, value } = await reader.read();
    if (done) return;
    buffer += decoder.decode(value, { stream: true });
    const lines = buffer.split(/\r?\n/);
    buffer = lines.pop() ?? "";
    for (const line of lines) {
      if (!line) { dispatch(); continue; }
      if (line.startsWith("event:")) eventType = line.slice(6).trim();
      if (line.startsWith("data:")) dataLines.push(line.slice(5).trimStart());
    }
  }
}

function normalizePhoneNumber(phoneNumber: string): string {
  const compact = phoneNumber.trim().replace(/[\s().-]/g, "");
  if (compact.startsWith("+")) return compact;
  if (compact.startsWith("00")) return `+${compact.slice(2)}`;
  return `+${compact}`;
}

export const api = {
  login: (email: string, password: string) => post<Tokens>("/auth/login", { email: email.trim(), password }),
  me: () => get<UserProfile>("/users/me"),
  updateMe: (profile: UpdateUserProfile) => put<UserProfile>("/users/me", profile),
  changePassword: (password: ChangePasswordRequest) => put<void>("/users/me/password", password),
  requestRegistrationCode: (email: string, phoneNumber: string, purpose: RegistrationPurpose) =>
    post<SmsCodeChallenge>("/auth/registration/request-code", {
      email: email.trim(), phoneNumber: normalizePhoneNumber(phoneNumber), purpose,
    }),
  verifyRegistrationCode: (challengeId: string, code: string) =>
    post<SmsVerificationTicket>("/auth/registration/verify-code", { challengeId, code }),
  register: (fullName: string, email: string, password: string, phoneNumber: string, verificationToken: string) =>
    post<Tokens>("/auth/register", {
      fullName, email: email.trim(), password, phoneNumber: normalizePhoneNumber(phoneNumber), verificationToken,
    }),
  nearbyDoctors: (lat: number, lon: number, radius: number, specialization?: string) => {
    const q = new URLSearchParams({ latitude: String(lat), longitude: String(lon), radius: String(radius) });
    if (specialization) q.set("specialization", specialization);
    return get<NearbyDoctor[]>(`/doctors/nearby?${q}`);
  },
  specializations: () => get<string[]>("/doctors/specializations"),
  nearbyPlaces: (lat: number, lon: number, radius: number, type: string) =>
    get<NearbyPlace[]>(`/places/nearby?latitude=${lat}&longitude=${lon}&radius=${radius}&type=${type}`),
  pharmacyCatalog: (query: string, latitude?: number, longitude?: number, limit = 50) => {
    const params = new URLSearchParams({ query, limit: String(limit) });
    if (latitude !== undefined && longitude !== undefined) {
      params.set("latitude", String(latitude));
      params.set("longitude", String(longitude));
    }
    return get<PharmacyCatalogOffer[]>(`/pharmacy-catalog?${params}`);
  },
  geocode: (q: string) => get<GeoResult[]>(`/maps/geocode?q=${encodeURIComponent(q)}`),
  mapSummary: () => get<MapSummary>("/maps/summary"),
  doctor: (id: number) => get<DoctorProfile>(`/doctors/${id}`),
  reviews: (id: number) => get<Review[]>(`/doctors/${id}/reviews`),
  slots: (id: number, date: string) => get<string[]>(`/doctors/${id}/slots?date=${date}`),
  book: (doctorId: number, startsAt: string, type: string, memberId?: string) =>
    post<Appointment>("/appointments", { doctorId, startsAt, type, memberId }),
  myAppointments: () => get<Appointment[]>("/appointments/mine"),
  cancel: (id: string) => request<void>(`/appointments/${id}`, { method: "DELETE" }),
  review: (appointmentId: string, rating: number, comment: string) => post("/reviews", { appointmentId, rating, comment }),
  share: (doctorId: number) => post("/consents", { doctorId, scopes: ["TIMELINE", "PRESCRIPTIONS"], days: 30 }),
  prescriptions: () => get<Prescription[]>("/prescriptions/mine"),
  family: () => get<FamilyMember[]>("/family"),
  addMember: (fullName: string, relation: string) => post<FamilyMember>("/family", { fullName, relation }),
  growth: (memberId: string) => get<GrowthResponse>(`/family/${memberId}/growth`),
  measurements: (memberId: string, type: WellnessMeasurementType, since?: string) => {
    const query = new URLSearchParams({ type });
    if (since) query.set("since", since);
    return get<HealthPoint[]>(`/family/${memberId}/measurements?${query}`);
  },
  addMeasurement: (memberId: string, type: WellnessMeasurementType, value: number) =>
    post<void>(`/family/${memberId}/measurements`, { type, value }),
  timeline: (page = 0, memberId?: string) => {
    const query = new URLSearchParams({ page: String(page) });
    if (memberId) query.set("memberId", memberId);
    return get<TimelineEvent[]>(`/timeline?${query}`);
  },
  journey: () => get<JourneyStep[]>("/journey"),
  notifications: () => get<AppNotification[]>("/notifications"),
  unreadNotificationCount: () => get<{ count: number }>("/notifications/unread-count"),
  markNotificationRead: (id: string) => post<void>(`/notifications/${id}/read`),
  pushStatus: () => get<{ configured: boolean }>("/notifications/push-status"),
  peers: () => get<ChatPeer[]>("/messages/peers"),
  conversation: (peerId: string) => get<ChatMessage[]>(`/messages/with/${peerId}`),
  sendMessage: (recipientId: string, body: string) =>
    post<ChatMessage>("/messages", { recipientId, body }),
  sendMessageMedia: (recipientId: string, body: string, file: File) => {
    const data = new FormData();
    data.append("recipientId", recipientId);
    if (body.trim()) data.append("body", body.trim());
    data.append("file", file);
    return request<ChatMessage>("/messages/media", { method: "POST", body: data });
  },
  messageMedia: (messageId: string) => requestBlob(`/messages/${messageId}/media`),
  registerPushDevice: async (token: string) => {
    await post<void>("/notifications/devices", { token, platform: "WEB" });
    localStorage.setItem("pushToken", token);
  },
  subscribeEvents: consumeEvents,
};
