import Testing
import Foundation
@testable import GAIA

// @MainActor required: WeatherManager is @MainActor so its init() is too.
// Without this the test suite (nonisolated by default) can't instantiate it.
@MainActor
@Suite("Weather Mood Mapping")
struct WeatherManagerTests {

    let manager = WeatherManager()

    @Test("Midday in summer → .hot")
    func middaySummer() {
        #expect(manager.mood(for: .midday, season: .summer) == .hot)
    }

    @Test("Midday in spring → .clear")
    func middaySpring() {
        #expect(manager.mood(for: .midday, season: .spring) == .clear)
    }

    @Test("Night → .cold regardless of season",
          arguments: [WeatherManager.Season.spring, .summer, .autumn, .winter])
    func nightAlwaysCold(season: WeatherManager.Season) {
        #expect(manager.mood(for: .night, season: season) == .cold)
    }

    @Test("Dawn → .clear regardless of season",
          arguments: [WeatherManager.Season.spring, .summer, .autumn, .winter])
    func dawnAlwaysClear(season: WeatherManager.Season) {
        #expect(manager.mood(for: .dawn, season: season) == .clear)
    }

    @Test("Afternoon in winter → .cold")
    func afternoonWinter() {
        #expect(manager.mood(for: .afternoon, season: .winter) == .cold)
    }

    @Test("Afternoon in summer → .cloudy")
    func afternoonSummer() {
        #expect(manager.mood(for: .afternoon, season: .summer) == .cloudy)
    }

    @Test("Hour 2 → .night")
    func hour2IsNight() {
        #expect(WeatherManager.timeSlot(for: 2) == .night)
    }

    @Test("Hour 6 → .dawn")
    func hour6IsDawn() {
        #expect(WeatherManager.timeSlot(for: 6) == .dawn)
    }

    @Test("Hour 13 → .midday")
    func hour13IsMidday() {
        #expect(WeatherManager.timeSlot(for: 13) == .midday)
    }

    @Test("Hour 20 → .evening")
    func hour20IsEvening() {
        #expect(WeatherManager.timeSlot(for: 20) == .evening)
    }

    @Test("Month 7 → .summer")
    func month7IsSummer() {
        #expect(WeatherManager.season(for: 7) == .summer)
    }

    @Test("Month 12 → .winter")
    func month12IsWinter() {
        #expect(WeatherManager.season(for: 12) == .winter)
    }

    @Test("Month 4 → .spring")
    func month4IsSpring() {
        #expect(WeatherManager.season(for: 4) == .spring)
    }

    @Test("Month 10 → .autumn")
    func month10IsAutumn() {
        #expect(WeatherManager.season(for: 10) == .autumn)
    }
}
