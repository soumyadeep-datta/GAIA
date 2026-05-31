import ARKit
import Foundation

// WorldMemoryManager saves and loads ARWorldMaps keyed by a location ID.
// When a user returns to a place they've played before, GAIA loads the
// saved world map — ARKit re-localises faster and the session feels
// continuous across visits.
//
// Location IDs are derived from GPS coordinates rounded to ~100m grid cells
// so nearby points share the same key. Falls back to a timestamp ID when
// GPS is unavailable.

class WorldMemoryManager {

    private let fileManager = FileManager.default

    // MARK: - Location ID

    func locationID(from coordinate: CLLocationCoordinate2D) -> String {
        // Round to 3 decimal places ≈ 111m grid at equator
        let lat = (coordinate.latitude  * 1000).rounded() / 1000
        let lon = (coordinate.longitude * 1000).rounded() / 1000
        return "loc_\(lat)_\(lon)"
    }

    // MARK: - Save

    func saveWorldMap(_ worldMap: ARWorldMap, id: String) {
        do {
            let data = try NSKeyedArchiver.archivedData(
                withRootObject: worldMap,
                requiringSecureCoding: true
            )
            try data.write(to: mapURL(for: id), options: .atomic)
            print("🗺️ World map saved for location: \(id)")
        } catch {
            print("⚠️ Failed to save world map: \(error)")
        }
    }

    // MARK: - Load

    func loadWorldMap(id: String) -> ARWorldMap? {
        let url = mapURL(for: id)
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        do {
            let data   = try Data(contentsOf: url)
            let map    = try NSKeyedUnarchiver.unarchivedObject(
                ofClass: ARWorldMap.self,
                from: data
            )
            print("🗺️ World map loaded for location: \(id)")
            return map
        } catch {
            print("⚠️ Failed to load world map: \(error)")
            return nil
        }
    }

    // MARK: - Check

    func hasMap(for id: String) -> Bool {
        fileManager.fileExists(atPath: mapURL(for: id).path)
    }

    // MARK: - Session Config with Saved Map

    /// Returns a world tracking config pre-loaded with a saved map if one
    /// exists for this location — ARKit will re-localise against it on startup.
    func configWithSavedMap(id: String) -> ARWorldTrackingConfiguration {
        let config = ARWorldTrackingConfiguration()
        config.planeDetection       = [.horizontal, .vertical]
        config.environmentTexturing = .automatic

        if let map = loadWorldMap(id: id) {
            config.initialWorldMap = map
            print("🗺️ Resuming session with saved world map")
        }

        return config
    }

    // MARK: - Private

    private func mapURL(for id: String) -> URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("worldmap_\(id).arexperience")
    }
}
