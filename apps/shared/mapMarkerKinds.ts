export type MapMarkerKind = "doctor" | "clinic" | "hospital" | "laboratory" | "pharmacy";

export const MAP_MARKER_KIND_BY_TYPE: Record<string, MapMarkerKind> = {
  CLINIC: "clinic",
  HOSPITAL: "hospital",
  LABORATORY: "laboratory",
  PHARMACY: "pharmacy",
};
