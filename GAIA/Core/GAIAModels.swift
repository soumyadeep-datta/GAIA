import SwiftData
import Foundation

@Model
final class SessionRecord {
    var date:        Date
    var biomeName:   String
    var locationID:  String
    var durationSec: Double
    var weatherMood: String

    init(biome: Biome,
         locationID: String,
         duration: Double,
         mood: WeatherMood) {
        self.date        = Date()
        self.biomeName   = biome.rawValue
        self.locationID  = locationID
        self.durationSec = duration
        self.weatherMood = "\(mood)"
    }

    var biome: Biome {
        Biome(rawValue: biomeName) ?? .unknown
    }
}
