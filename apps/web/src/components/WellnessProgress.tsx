import { useCallback, useEffect, useRef, useState } from "react";
import { useI18n } from "../i18n";
import { api, GrowthResponse, HealthPoint } from "../services/api";

interface WellnessData {
  growth: GrowthResponse;
  stepsToday: number | null;
  waterTodayMl: number;
}

function latest(points: HealthPoint[] | undefined): number | null {
  return points?.length ? points[points.length - 1].value : null;
}

function todayValue(points: HealthPoint[], today: string): number | null {
  const entry = [...points].reverse().find((point) => new Date(point.at).toDateString() === today);
  return entry?.value ?? null;
}

type BodyShape = "slim" | "lean" | "athletic" | "average" | "broad";

function bodyShapeForBmi(bmi: number | null): BodyShape {
  if (bmi === null) return "average";
  if (bmi < 18.5) return "slim";
  if (bmi < 21.5) return "lean";
  if (bmi < 25) return "athletic";
  if (bmi < 30) return "average";
  return "broad";
}

function BodySilhouette({ bmi, label }: { bmi: number | null; label: string }) {
  const shape = bodyShapeForBmi(bmi);
  return (
    <img
      key={shape}
      className="wellness-silhouette"
      src={`/body_${shape}.svg`}
      alt={label}
    />
  );
}

function StepProgressArc({
  steps,
  goal,
  label,
  goalLabel,
  unit,
}: {
  steps: number | null;
  goal: number;
  label: string;
  goalLabel: string;
  unit: string;
}) {
  const [animatedSteps, setAnimatedSteps] = useState(0);
  const currentSteps = useRef(0);
  const frame = useRef<number | null>(null);

  useEffect(() => {
    const target = steps === null ? 0 : Math.max(0, Math.round(steps));
    if (frame.current !== null) cancelAnimationFrame(frame.current);

    const prefersReducedMotion =
      window.matchMedia?.("(prefers-reduced-motion: reduce)").matches ?? false;
    if (steps === null || prefersReducedMotion) {
      currentSteps.current = target;
      setAnimatedSteps(target);
      return;
    }

    const start = currentSteps.current;
    const startedAt = performance.now();
    const duration = 900;
    const animate = (now: number) => {
      const progress = Math.min(1, (now - startedAt) / duration);
      const eased = 1 - (1 - progress) ** 3;
      const next = Math.round(start + (target - start) * eased);
      currentSteps.current = next;
      setAnimatedSteps(next);
      if (progress < 1) {
        frame.current = requestAnimationFrame(animate);
      } else {
        frame.current = null;
      }
    };

    frame.current = requestAnimationFrame(animate);
    return () => {
      if (frame.current !== null) cancelAnimationFrame(frame.current);
      frame.current = null;
    };
  }, [steps]);

  const progress = Math.max(0, Math.min(1, animatedSteps / goal));
  const accessibleLabel =
    steps === null
      ? `${label}: —. ${goalLabel}: ${goal.toLocaleString()} ${unit}`
      : `${label}: ${steps.toLocaleString()} ${unit}. ${goalLabel}: ${goal.toLocaleString()} ${unit}`;

  return (
    <div className="wellness-step-progress" role="img" aria-label={accessibleLabel}>
      <svg viewBox="0 0 200 112" aria-hidden="true">
        <path className="wellness-step-arc-track" d="M 14 100 A 86 86 0 0 1 186 100" />
        <path
          className="wellness-step-arc-fill"
          d="M 14 100 A 86 86 0 0 1 186 100"
          pathLength={100}
          strokeDasharray="100"
          strokeDashoffset={100 - progress * 100}
        />
      </svg>
      <div className="wellness-step-progress-copy">
        <strong>{steps === null ? "—" : animatedSteps.toLocaleString()}</strong>
        <span>{label}</span>
        <small>{goalLabel}: {goal.toLocaleString()} {unit}</small>
      </div>
    </div>
  );
}

function WaterGlass({ amount, label }: { amount: number; label: string }) {
  const fill = Math.max(0, Math.min(1, amount / 2000));
  const y = 132 - fill * 112;
  return (
    <svg className="wellness-water-glass" viewBox="0 0 100 150" role="img" aria-label={`${amount} ml ${label}`}>
      <defs>
        <clipPath id="wellness-glass-clip">
          <path d="M24 13h52l-7 119c-12 6-26 6-38 0L24 13Z" />
        </clipPath>
      </defs>
      <g clipPath="url(#wellness-glass-clip)">
        <path className="wellness-water-fill" d="M20 20 Q37 15 50 20 T80 20 V145 H20Z" transform={`translate(0 ${y - 20})`} />
      </g>
      <path d="M24 13h52l-7 119c-12 6-26 6-38 0L24 13Z" fill="none" stroke="#4aa5ce" strokeWidth="4" strokeLinejoin="round" />
      <path d="M31 22 36 113" fill="none" stroke="#fff" strokeOpacity=".8" strokeWidth="4" strokeLinecap="round" />
    </svg>
  );
}

export default function WellnessProgress({ memberId }: { memberId: string | null }) {
  const { t } = useI18n();
  const [data, setData] = useState<WellnessData | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [waterValue, setWaterValue] = useState("250");

  const load = useCallback(async () => {
    if (!memberId) {
      setLoading(false);
      setData(null);
      return;
    }
    setLoading(true);
    setError(null);
    try {
      const today = new Date().toDateString();
      const start = new Date();
      start.setHours(0, 0, 0, 0);
      const since = start.toISOString();
      const [growth, steps, water] = await Promise.all([
        api.growth(memberId),
        api.measurements(memberId, "STEP_COUNT", since),
        api.measurements(memberId, "WATER_ML", since),
      ]);
      setData({
        growth,
        stepsToday: todayValue(steps, today),
        waterTodayMl: water
          .filter((point) => new Date(point.at).toDateString() === today)
          .reduce((total, point) => total + point.value, 0),
      });
    } catch (reason) {
      setError((reason as { message?: string }).message ?? t("wellnessLoadFailed"));
    } finally {
      setLoading(false);
    }
  }, [memberId, t]);

  useEffect(() => { void load(); }, [load]);

  async function saveWater() {
    const amount = Number(waterValue);
    if (!memberId || !Number.isFinite(amount) || amount <= 0 || saving) return;
    setSaving(true);
    setError(null);
    try {
      await api.addMeasurement(memberId, "WATER_ML", amount);
      setWaterValue("250");
      await load();
    } catch (reason) {
      setError((reason as { message?: string }).message ?? t("wellnessSaveFailed"));
    } finally {
      setSaving(false);
    }
  }

  if (!memberId) return null;

  const height = latest(data?.growth.series.HEIGHT);
  const weight = latest(data?.growth.series.WEIGHT);
  const bmi = data?.growth.latestBmi ?? null;
  const steps = data?.stepsToday ?? null;
  const water = data?.waterTodayMl ?? 0;

  return (
    <section className="wellness-progress" aria-labelledby="wellness-title">
      <div className="wellness-heading">
        <div>
          <h2 id="wellness-title">{t("wellnessTitle")}</h2>
          <p>{t("wellnessIntro")}</p>
        </div>
        {error && <p className="wellness-error" role="alert">{error}</p>}
      </div>
      <div className="wellness-layout">
        <article className="wellness-body">
          <div className="wellness-figure">
            <StepProgressArc
              steps={steps}
              goal={10000}
              label={t("stepsToday")}
              goalLabel={t("stepGoal")}
              unit={t("stepsUnit")}
            />
            <BodySilhouette bmi={bmi} label={t("bodyShape")} />
            {bmi !== null && <span className="wellness-bmi">{t("bmiLabel")} {bmi.toFixed(1)}</span>}
          </div>
          <div className="wellness-body-details">
            <h3>{t("bodyShape")}</h3>
            <p className="wellness-context">{t("bmiDisclaimer")}</p>
            <div className="wellness-measures">
              <span><strong>{height === null ? "—" : `${height} cm`}</strong>{t("height")}</span>
              <span><strong>{weight === null ? "—" : `${weight} kg`}</strong>{t("weight")}</span>
            </div>
          </div>
        </article>
        <article className="wellness-water">
          <div className="wellness-water-copy">
            <h3>{t("hydration")}</h3>
            <p>{t("waterLogHint")}</p>
            <strong>{loading ? "—" : `${Math.round(water).toLocaleString()} ml`}</strong>
            <span>{t("waterToday")}</span>
            <form className="wellness-water-entry" onSubmit={(event) => {
              event.preventDefault();
              void saveWater();
            }}>
              <label>
                <span>{t("waterAmountMl")}</span>
                <input type="number" min="1" step="1" required value={waterValue} onChange={(event) => setWaterValue(event.target.value)} />
              </label>
              <button type="submit" disabled={saving || loading}>
                {saving ? t("saving") : t("addWater")}
              </button>
            </form>
          </div>
          <WaterGlass amount={water} label={t("waterToday")} />
        </article>
      </div>
    </section>
  );
}
