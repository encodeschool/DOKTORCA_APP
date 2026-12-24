const API_URL = import.meta.env.VITE_API_URL ??
  (import.meta.env.DEV ? "http://localhost:8080/api/v1" : "https://api-doktorcha.encode.uz/api/v1");

export interface ApiError { code: string; message: string; details: string[] }
export interface Tokens { accessToken: string; refreshToken: string; role: string }
export interface UserProfile { id: string; email: string; fullName: string; phoneNumber?: string | null; role: string }
export interface UpdateUserProfile { fullName: string }
export interface ChangePasswordRequest { currentPassword: string; newPassword: string }
export interface SmsCodeChallenge { challengeId: string; expiresAt: string }
export interface SmsVerificationTicket { verificationToken: string }

export interface NearbyDoctor {
  id: number; fullName: string; specialization: string; clinicName: string;
  rating: number; consultationPrice: number; latitude: number; longitude: number; distanceKm: number;
  imageUrl?: string;
}
export interface NearbyPlace {
  id: number; type: string; name: string; address?: string; phone?: string; openingHours?: string;
  website?: string; email?: string; imageUrl?: string; latitude: number; longitude: number; distanceKm: number;
}
export type FacilityType = "CLINIC" | "HOSPITAL" | "LABORATORY" | "PHARMACY";
export interface ManagedDoctor {
  id: number; fullName: string; specialization: string; clinicName: string; address?: string | null;
  city?: string | null; latitude: number; longitude: number; rating: number; reviewsCount: number;
  experienceYears: number; consultationPrice: number; languages?: string | null; onlineAvailable: boolean;
}
export interface ManagedPlace {
  id: number; type: FacilityType; name: string; address?: string | null; city?: string | null;
  phone?: string | null; openingHours?: string | null; latitude: number; longitude: number;
}
export interface NewDoctor {
  fullName: string; specialization: string; clinicName: string; address: string; city: string;
  latitude: number; longitude: number; experienceYears: number; consultationPrice: number;
  languages: string; onlineAvailable: boolean; email?: string;
}
export interface DoctorApplication {
  id: number; fullName: string; email: string; specialization: string; clinicName: string;
  address?: string | null; city?: string | null; latitude: number; longitude: number;
  experienceYears: number; consultationPrice: number; languages?: string | null;
  onlineAvailable: boolean; submittedAt: string;
}
export type DoctorRegistrationRequest = NewDoctor & {
  email: string; password: string; phoneNumber: string; verificationToken: string;
};
export interface DoctorRegistrationReceipt { status: string; message: string }
export interface NewPlace {
  type: FacilityType; name: string; address: string; city: string; phone: string;
  openingHours: string; latitude: number; longitude: number;
}
export interface PlaceHit {
  name: string; type: string; address?: string; phone?: string; openingHours?: string;
  website?: string; email?: string; imageUrl?: string;
  latitude: number; longitude: number; distanceKm: number;
}
export interface GeoResult { displayName: string; latitude: number; longitude: number }
export interface PharmacyCatalogOffer {
  source: string; sourceProductId: string; name: string; manufacturer?: string | null;
  imageUrl?: string | null; productUrl: string; price: number; currency: string;
  pharmacyName: string; pharmacyAddress?: string | null; pharmacyCity?: string | null;
  openingHours?: string | null; placeId?: number | null; latitude?: number | null;
  longitude?: number | null; distanceKm?: number | null; available: boolean; lastSeenAt: string;
}
export interface Appointment {
  id: string; doctorId: number; patientId: string; patientName: string; patientEmail: string;
  doctorName: string; clinicName: string; startsAt: string; type: string; status: string;
  memberId?: string | null; memberName?: string | null; memberRelation?: string | null;
  visitSummary?: string | null; diagnosis?: string | null; treatmentPlan?: string | null; followUp?: string | null;
  prescription?: AppointmentPrescription | null;
}
export interface AppointmentPrescriptionItem {
  name: string; dose?: string | null; frequency?: string | null;
  duration?: string | null; instructions?: string | null;
}
export interface AppointmentPrescription {
  id: string; notes?: string | null; items: AppointmentPrescriptionItem[]; issuedAt: string;
}
export interface VisitSummary {
  visitSummary: string; diagnosis: string; treatmentPlan: string; followUp: string;
  prescription?: { notes: string; items: PrescriptionItem[] };
}
export interface Patient { id: string; fullName: string; email: string }
export interface AppNotification { id: string; type: string; title: string; body?: string; read: boolean; createdAt: string }
export interface WellnessSummary {
  recentlyActiveProfiles: number;
  averageLatestBmi: number | null;
  averageStepsToday: number | null;
  averageWaterMlToday: number | null;
}
export interface ChatMessage { id: string; senderId: string; recipientId: string; body: string; sentAt: string }
export interface TimelineEvent { id: string; type: string; title: string; details?: string; occurredAt: string }
export interface PrescriptionItem { name: string; dose: string; frequency: string; duration: string; instructions: string }
export const NOTIFICATIONS_UPDATED_EVENT = "salomat:notifications-updated";

/** The only place that talks to the backend. Pages never call fetch directly. */
async function request<T>(path: string, init: RequestInit = {}, allowRefresh = true): Promise<T> {
  const isAuthRequest = path.startsWith("/auth/");
  const token = isAuthRequest ? null : localStorage.getItem("accessToken");
  const res = await fetch(`${API_URL}${path}`, {
    ...init,
    headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}), ...init.headers },
  });
  if (res.status === 401 && token && allowRefresh && !isAuthRequest) {
    const refreshToken = localStorage.getItem("refreshToken");
    if (refreshToken) {
      const refreshResponse = await fetch(`${API_URL}/auth/refresh`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ refreshToken }),
      });
      if (refreshResponse.ok) {
        const refreshed = await refreshResponse.json() as Tokens;
        session.save(refreshed);
        return request<T>(path, init, false);
      }
      session.clear();
    }
  }
  if (!res.ok) {
    const err: ApiError = await res.json().catch(() => ({ code: "NETWORK", message: "Request failed", details: [] }));
    throw err;
  }
  return res.status === 204 ? (undefined as T) : res.json();
}
const get = <T,>(path: string) => request<T>(path);
const post = <T,>(path: string, body?: unknown) => request<T>(path, { method: "POST", body: body ? JSON.stringify(body) : undefined });
const put = <T,>(path: string, body: unknown) => request<T>(path, { method: "PUT", body: JSON.stringify(body) });

function normalizePhoneNumber(phoneNumber: string): string {
  const compact = phoneNumber.trim().replace(/[\s().-]/g, "");
  if (compact.startsWith("+")) return compact;
  if (compact.startsWith("00")) return `+${compact.slice(2)}`;
  return `+${compact}`;
}

export const session = {
  role: () => localStorage.getItem("role") ?? "",
  isLoggedIn: () => !!localStorage.getItem("accessToken"),
  save: (t: Tokens) => {
    localStorage.setItem("accessToken", t.accessToken);
    localStorage.setItem("refreshToken", t.refreshToken);
    localStorage.setItem("role", t.role);
  },
  clear: () => {
    localStorage.removeItem("accessToken");
    localStorage.removeItem("refreshToken");
    localStorage.removeItem("role");
  },
};

export const api = {
  login: (email: string, password: string) => post<Tokens>("/auth/login", { email: email.trim(), password }),
  me: () => get<UserProfile>("/users/me"),
  updateMe: (profile: UpdateUserProfile) => put<UserProfile>("/users/me", profile),
  changePassword: (password: ChangePasswordRequest) => put<void>("/users/me/password", password),
  requestDoctorRegistrationCode: (email: string, phoneNumber: string) =>
    post<SmsCodeChallenge>("/auth/registration/request-code", {
      email: email.trim(), phoneNumber: normalizePhoneNumber(phoneNumber), purpose: "DOCTOR",
    }),
  verifyRegistrationCode: (challengeId: string, code: string) =>
    post<SmsVerificationTicket>("/auth/registration/verify-code", { challengeId, code }),
  registerDoctor: (registration: DoctorRegistrationRequest) =>
    post<DoctorRegistrationReceipt>("/auth/register-doctor", {
      ...registration,
      phoneNumber: normalizePhoneNumber(registration.phoneNumber),
    }),
  acceptDoctorInvitation: (token: string, password: string) =>
    post<Tokens>("/auth/accept-doctor-invitation", { token, password }),
  stats: () => get<Record<string, number>>("/admin/stats"),
  wellnessSummary: () => get<WellnessSummary>("/admin/wellness-summary"),
  adminDoctors: () => get<ManagedDoctor[]>("/admin/doctors"),
  createDoctor: (doctor: NewDoctor) => post<ManagedDoctor>("/admin/doctors", doctor),
  doctorApplications: () => get<DoctorApplication[]>("/admin/doctor-applications"),
  approveDoctorApplication: (id: number) => post<ManagedDoctor>(`/admin/doctor-applications/${id}/approve`),
  adminPlaces: () => get<ManagedPlace[]>("/admin/places"),
  createPlace: (place: NewPlace) => post<ManagedPlace>("/admin/places", place),
  specializations: () => get<string[]>("/doctors/specializations"),
  nearbyDoctors: (lat: number, lon: number, radius: number, specialization?: string) => {
    const q = new URLSearchParams({ latitude: String(lat), longitude: String(lon), radius: String(radius) });
    if (specialization) q.set("specialization", specialization);
    return get<NearbyDoctor[]>(`/doctors/nearby?${q}`);
  },
  nearbyPlaces: (lat: number, lon: number, radius: number, type: string) =>
    get<NearbyPlace[]>(`/places/nearby?latitude=${lat}&longitude=${lon}&radius=${radius}&type=${type}`),
  discover: (lat: number, lon: number, radiusKm: number, type: string) =>
    get<PlaceHit[]>(`/maps/discover?latitude=${lat}&longitude=${lon}&radius=${radiusKm * 1000}&type=${type}`),
  geocode: (q: string) => get<GeoResult[]>(`/maps/geocode?q=${encodeURIComponent(q)}`),
  pharmacyCatalog: (query: string, limit = 20) => {
    const params = new URLSearchParams({ query, limit: String(limit) });
    return get<PharmacyCatalogOffer[]>(`/pharmacy-catalog?${params}`);
  },
  doctorAppointments: () => get<Appointment[]>("/doctor/appointments"),
  startAppointmentReview: (id: string) => post<Appointment>(`/appointments/${id}/start-review`),
  completeAppointment: (id: string, summary: VisitSummary) =>
    post<Appointment>(`/appointments/${id}/complete`, summary),
  patients: () => get<Patient[]>("/doctor/patients"),
  patientTimeline: (id: string) => get<TimelineEvent[]>(`/doctor/patients/${id}/timeline`),
  prescribe: (patientId: string, notes: string, items: PrescriptionItem[]) => post("/prescriptions", { patientId, notes, items }),
  notifications: () => get<AppNotification[]>("/notifications"),
  unreadNotificationCount: () => get<{ count: number }>("/notifications/unread-count"),
  markRead: async (id: string) => {
    await post<void>(`/notifications/${id}/read`);
    window.dispatchEvent(new Event(NOTIFICATIONS_UPDATED_EVENT));
  },
  peers: () => get<{ id: string; fullName: string }[]>("/messages/peers"),
  conversation: (peerId: string) => get<ChatMessage[]>(`/messages/with/${peerId}`),
  sendMessage: (recipientId: string, body: string) => post("/messages", { recipientId, body }),
};
