import Foundation
import Combine

@MainActor
class WeatherManager: ObservableObject {
    @Published var currentMood:    WeatherMood = .clear
    @Published var conditionLabel: String = "—"
    @Published var temperature:    String = "—"

    private var updateTimer: Timer?

    func startUpdating() {
        update()
        // FIX: unwrap self with guard let before the timer body so we never
        // capture a weak optional var inside a @Sendable closure.
        // The Task { @MainActor in } wrapper is also removed — startUpdating()
        // is called from @MainActor context, so the timer is scheduled on the
        // main RunLoop and its callback already runs on the main thread.
        updateTimer = Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { [weak self] _ in
            guard let self else { return }
            // [self] captures the already-unwrapped constant from guard let above,
            // not the weak optional var — this is what Swift 6 requires.
            Task { @MainActor [self] in self.update() }
        }
    }

    private func update() {
        let now    = Date()
        let hour   = Calendar.current.component(.hour,  from: now)
        let month  = Calendar.current.component(.month, from: now)
        let slot   = Self.timeSlot(for: hour)
        let season = Self.season(for: month)

        conditionLabel = "\(slot.label) · \(season.label)"
        currentMood    = mood(for: slot, season: season)

        switch currentMood {
        case .hot:  temperature = "91°F"
        case .cold: temperature = "28°F"
        default:    temperature = "68°F"
        }
    }

    // internal for unit testing
    func mood(for slot: TimeSlot, season: Season) -> WeatherMood {
        switch (slot, season) {
        case (.night, _):           return .cold
        case (.dawn, _):            return .clear
        case (.midday, .summer):    return .hot
        case (.midday, _):          return .clear
        case (.afternoon, .winter): return .cold
        case (.afternoon, _):       return .cloudy
        case (.evening, _):         return .clear
        default:                    return .clear
        }
    }

    // MARK: - Time Slot

    enum TimeSlot: Equatable {
        case night, dawn, morning, midday, afternoon, evening

        var label: String {
            switch self {
            case .night:     return "Night"
            case .dawn:      return "Dawn"
            case .morning:   return "Morning"
            case .midday:    return "Midday"
            case .afternoon: return "Afternoon"
            case .evening:   return "Evening"
            }
        }
    }

    // MARK: - Season

    enum Season: Equatable {
        case spring, summer, autumn, winter

        var label: String {
            switch self {
            case .spring: return "Spring"
            case .summer: return "Summer"
            case .autumn: return "Autumn"
            case .winter: return "Winter"
            }
        }
    }

    // MARK: - Helpers (static so tests can call directly)

    static func timeSlot(for hour: Int) -> TimeSlot {
        switch hour {
        case 0..<5:   return .night
        case 5..<8:   return .dawn
        case 8..<12:  return .morning
        case 12..<15: return .midday
        case 15..<19: return .afternoon
        default:      return .evening
        }
    }

    static func season(for month: Int) -> Season {
        switch month {
        case 3...5:  return .spring
        case 6...8:  return .summer
        case 9...11: return .autumn
        default:     return .winter
        }
    }
}
