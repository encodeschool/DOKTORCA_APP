import SwiftUI
import WidgetKit

private let widgetGroupId = "group.uz.encode.doktorca"

struct StepCountEntry: TimelineEntry {
  let date: Date
  let steps: Int
  let goal: Int
  let stepsLabel: String
  let goalLabel: String
  let stepsUnit: String
}

struct StepCountProvider: TimelineProvider {
  func placeholder(in context: Context) -> StepCountEntry {
    StepCountEntry(
      date: Date(),
      steps: 0,
      goal: 4000,
      stepsLabel: "Steps today",
      goalLabel: "Daily target",
      stepsUnit: "steps"
    )
  }

  func getSnapshot(in context: Context, completion: @escaping (StepCountEntry) -> Void) {
    completion(readEntry())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<StepCountEntry>) -> Void) {
    let entry = readEntry()
    let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
    completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
  }

  private func readEntry() -> StepCountEntry {
    let defaults = UserDefaults(suiteName: widgetGroupId)
    return StepCountEntry(
      date: Date(),
      steps: defaults?.integer(forKey: "stepsToday") ?? 0,
      goal: max(1, defaults?.integer(forKey: "stepGoal") ?? 4000),
      stepsLabel: defaults?.string(forKey: "stepsLabel") ?? "Steps today",
      goalLabel: defaults?.string(forKey: "goalLabel") ?? "Daily target",
      stepsUnit: defaults?.string(forKey: "stepsUnitLabel") ?? "steps"
    )
  }
}

struct StepCountWidgetView: View {
  let entry: StepCountProvider.Entry
  private let pine = Color(red: 18 / 255, green: 60 / 255, blue: 53 / 255)
  private let citron = Color(red: 216 / 255, green: 233 / 255, blue: 145 / 255)

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(entry.stepsLabel)
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(.white.opacity(0.78))
      HStack(alignment: .firstTextBaseline, spacing: 5) {
        Text(entry.steps.formatted())
          .font(.system(size: 34, weight: .bold, design: .rounded))
          .minimumScaleFactor(0.7)
          .lineLimit(1)
          .foregroundStyle(.white)
        Spacer(minLength: 0)
        Image(systemName: "figure.walk")
          .font(.system(size: 20, weight: .semibold))
          .foregroundStyle(citron)
      }
      ProgressView(value: min(1, Double(entry.steps) / Double(entry.goal)))
        .tint(citron)
      Text("\(entry.goalLabel): \(entry.goal.formatted()) \(entry.stepsUnit)")
        .font(.system(size: 11, weight: .medium))
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .foregroundStyle(.white.opacity(0.78))
    }
    .padding(16)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .background(pine)
    .widgetURL(URL(string: "doktorca://activity"))
  }
}

@main
struct StepCountWidget: Widget {
  let kind = "StepCountWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: StepCountProvider()) { entry in
      StepCountWidgetView(entry: entry)
    }
    .configurationDisplayName("Daily steps")
    .description("See today's steps and your daily target.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
