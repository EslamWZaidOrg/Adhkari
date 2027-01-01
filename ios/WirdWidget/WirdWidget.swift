import SwiftUI
import WidgetKit

/// Shows the wird of the current time, like WirdWidgetProvider.kt. The data
/// comes from lib/features/widget/home_widget_sync.dart. The wird is chosen
/// here because the time of day changes while the app is closed.
private let appGroup = "group.app.adhkari.ios"

struct WirdData: Decodable {
  struct Wird: Decodable {
    let name: String
    let done_text: String
    let full_total: Int
  }
  struct Progress: Decodable {
    let done: Int
    let total: Int
    let started: Bool
    let completed: Bool
  }
  struct Khatma: Decodable {
    let from: String
    let day: String
    let text: String
    let later: String
  }
  let khatma: Khatma?
  let day: String
  let morning_start: Int
  let evening_start: Int
  let sleep_start: Int
  let days: [String: [Int]]?
  let eastern_digits: Bool
  let start: String
  let resume: String
  let size_text: String
  let progress_text: String
  let wirds: [String: Wird]
  let progress: [String: Progress]

  static func load() -> WirdData? {
    guard let text = UserDefaults(suiteName: appGroup)?.string(forKey: "wird") else { return nil }
    return try? JSONDecoder().decode(WirdData.self, from: Data(text.utf8))
  }

  /// The same rules as AppSettings.boundsAt and DayBounds in lib/core.
  func bounds(on date: Date) -> (morning: Int, evening: Int) {
    if let byPrayer = days?[dayKey(date)], byPrayer.count == 2 {
      return (byPrayer[0], byPrayer[1])
    }
    return (morning_start, evening_start)
  }

  func number(_ value: Int) -> String {
    let text = String(value)
    if !eastern_digits { return text }
    let eastern = Array("٠١٢٣٤٥٦٧٨٩")
    return String(text.map { $0.wholeNumberValue.map { eastern[$0] } ?? $0 })
  }
}

private var calendar: Calendar { Calendar(identifier: .gregorian) }

func dayKey(_ date: Date) -> String {
  let parts = calendar.dateComponents([.year, .month, .day], from: date)
  return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
}

struct WirdEntry: TimelineEntry {
  let date: Date
  var title = "افتح أذكاري"
  var progress: String?
  var action: String?
  var khatma: String?
  var link: URL?
  /// How much of the wird is read, from 0 to 1, for the lock screen.
  var fraction = 0.0

  static func at(_ date: Date, _ data: WirdData?) -> WirdEntry {
    var entry = WirdEntry(date: date)
    guard let data else { return entry }
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    let minute = parts.hour! * 60 + parts.minute!
    let (morning, evening) = data.bounds(on: date)
    let preferred: [String]
    if minute < morning || minute >= data.sleep_start {
      preferred = ["sleep", "evening", "morning"]
    } else if minute < evening {
      preferred = ["morning", "evening"]
    } else {
      preferred = ["evening", "morning"]
    }
    guard let kind = preferred.first(where: { data.wirds[$0] != nil }), let wird = data.wirds[kind]
    else { return entry }

    let day = minute < morning ? calendar.date(byAdding: .day, value: -1, to: date)! : date
    // Today's part of the khatma, or a general word on a day the app has not seen.
    if let khatma = data.khatma, dayKey(day) >= khatma.from {
      entry.khatma = khatma.day == dayKey(day) ? khatma.text : khatma.later
    }
    let progress = data.day == dayKey(day) ? data.progress[kind] : nil
    let done = progress?.done ?? 0
    let total = progress?.total ?? wird.full_total
    let completed = progress?.completed == true && (done == 0 || done == total)
    let started = progress?.started == true && !completed

    entry.title = completed ? wird.done_text : wird.name
    entry.fraction = completed ? 1 : Double(done) / Double(max(total, 1))
    if !completed {
      entry.progress = (started ? data.progress_text : data.size_text)
        .replacingOccurrences(of: "%1", with: data.number(started ? done : total))
        .replacingOccurrences(of: "%2", with: data.number(total))
      entry.action = started ? data.resume : data.start
    }
    entry.link = URL(string: "adhkari://session/\(kind)?homeWidget")
    return entry
  }
}

struct WirdTimeline: TimelineProvider {
  func placeholder(in context: Context) -> WirdEntry { WirdEntry(date: Date()) }

  func getSnapshot(in context: Context, completion: @escaping (WirdEntry) -> Void) {
    completion(WirdEntry.at(Date(), WirdData.load()))
  }

  /// One entry now and one at each change of the wird in the next two days.
  func getTimeline(in context: Context, completion: @escaping (Timeline<WirdEntry>) -> Void) {
    let now = Date()
    let data = WirdData.load()
    var dates = [now]
    if let data {
      for offset in 0..<3 {
        let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
        let (morning, evening) = data.bounds(on: day)
        for minute in [morning, evening, data.sleep_start] {
          if let date = calendar.date(
            bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day), date > now
          {
            dates.append(date)
          }
        }
      }
    }
    let entries = dates.sorted().map { WirdEntry.at($0, data) }
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

private let ivory = Color(red: 1.0, green: 0.992, blue: 0.973)
private let ink = Color(red: 0.106, green: 0.133, blue: 0.169)
private let muted = Color(red: 0.341, green: 0.365, blue: 0.4)
private let accent = Color(red: 0.478, green: 0.341, blue: 0.094)

/// The wird on the lock screen. The system draws it in one color.
@available(iOSApplicationExtension 16.0, *)
struct LockView: View {
  let family: WidgetFamily
  let entry: WirdEntry

  var body: some View {
    switch family {
    case .accessoryCircular:
      Gauge(value: entry.fraction) {
        Image(systemName: "book.fill")
      }
      .gaugeStyle(.accessoryCircularCapacity)
      .accessibilityLabel(entry.title)
    case .accessoryInline:
      Text(entry.title)
    default:
      VStack(alignment: .leading, spacing: 2) {
        Text(entry.title).font(.headline).lineLimit(1)
        if let progress = entry.progress {
          Text(progress).font(.caption).lineLimit(1)
          ProgressView(value: entry.fraction)
        }
        if let khatma = entry.khatma {
          Text(khatma).font(.caption2).lineLimit(1)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

/// The home screen or the lock screen, by the place the widget is put in.
struct WirdPlaced: View {
  @Environment(\.widgetFamily) private var family
  let entry: WirdEntry

  var body: some View {
    if #available(iOSApplicationExtension 16.0, *), family != .systemSmall, family != .systemMedium {
      lock
        .environment(\.layoutDirection, .rightToLeft)
        .widgetURL(entry.link)
    } else {
      WirdView(entry: entry).ivoryBackground()
    }
  }

  @available(iOSApplicationExtension 16.0, *)
  @ViewBuilder private var lock: some View {
    if #available(iOSApplicationExtension 17.0, *) {
      LockView(family: family, entry: entry).containerBackground(for: .widget) { Color.clear }
    } else {
      LockView(family: family, entry: entry)
    }
  }
}

struct WirdView: View {
  let entry: WirdEntry

  var body: some View {
    VStack(spacing: 4) {
      Text(entry.title)
        .font(.headline)
        .foregroundColor(ink)
        .multilineTextAlignment(.center)
        .lineLimit(2)
      if let progress = entry.progress {
        Text(progress).font(.subheadline).foregroundColor(muted).lineLimit(1)
      }
      if let khatma = entry.khatma {
        Text(khatma).font(.caption).foregroundColor(muted).lineLimit(1)
      }
      if let action = entry.action {
        Text(action)
          .font(.subheadline.bold())
          .foregroundColor(.white)
          .padding(.horizontal, 18)
          .padding(.vertical, 5)
          .background(Capsule().fill(accent))
          .padding(.top, 4)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .environment(\.layoutDirection, .rightToLeft)
    .widgetURL(entry.link)
  }
}

extension View {
  /// iOS 17 wants the background declared to the system; earlier ones draw it.
  @ViewBuilder func ivoryBackground() -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget) { ivory }
    } else {
      padding(12).background(ivory)
    }
  }
}

@main
struct WirdWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "WirdWidget", provider: WirdTimeline()) { entry in
      WirdPlaced(entry: entry)
    }
    .configurationDisplayName("أذكاري")
    .description("ورد الوقت الحالي وتقدمك فيه")
    .supportedFamilies(Self.families)
  }

  private static var families: [WidgetFamily] {
    var list: [WidgetFamily] = [.systemSmall, .systemMedium]
    if #available(iOSApplicationExtension 16.0, *) {
      list += [.accessoryRectangular, .accessoryCircular, .accessoryInline]
    }
    return list
  }
}
