import CoreLocation
import Foundation

// MARK: - Geo helpers

struct GeoPoint: Codable, Equatable, Hashable {
    var lat: Double
    var lon: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    init(lat: Double, lon: Double) {
        self.lat = lat
        self.lon = lon
    }

    init(_ coordinate: CLLocationCoordinate2D) {
        self.lat = coordinate.latitude
        self.lon = coordinate.longitude
    }
}

enum GeoMath {
    static let earthRadiusMeters = 6_371_000.0

    static func distanceMeters(from a: GeoPoint, to b: GeoPoint) -> Double {
        let dLat = (b.lat - a.lat) * .pi / 180
        let dLon = (b.lon - a.lon) * .pi / 180
        let la1 = a.lat * .pi / 180
        let la2 = b.lat * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(la1) * cos(la2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earthRadiusMeters * asin(sqrt(h))
    }

    static func bearingDegrees(from a: GeoPoint, to b: GeoPoint) -> Double {
        let dLon = (b.lon - a.lon) * .pi / 180
        let la1 = a.lat * .pi / 180
        let la2 = b.lat * .pi / 180
        let y = sin(dLon) * cos(la2)
        let x = cos(la1) * sin(la2) - sin(la1) * cos(la2) * cos(dLon)
        let deg = atan2(y, x) * 180 / .pi
        return (deg + 360).truncatingRemainder(dividingBy: 360)
    }

    static func destination(from start: GeoPoint, bearingDegrees: Double, distanceMeters: Double) -> GeoPoint {
        let d = distanceMeters / earthRadiusMeters
        let br = bearingDegrees * .pi / 180
        let la1 = start.lat * .pi / 180
        let lo1 = start.lon * .pi / 180
        let la2 = asin(sin(la1) * cos(d) + cos(la1) * sin(d) * cos(br))
        let lo2 = lo1 + atan2(sin(br) * sin(d) * cos(la1), cos(d) - sin(la1) * sin(la2))
        return GeoPoint(lat: la2 * 180 / .pi, lon: lo2 * 180 / .pi)
    }

    static func sectorPolygon(center: GeoPoint, radiusMeters: Double, azimuthDegrees: Double, beamDegrees: Double) -> [CLLocationCoordinate2D] {
        var points: [CLLocationCoordinate2D] = [center.coordinate]
        let start = azimuthDegrees - beamDegrees / 2
        let end = azimuthDegrees + beamDegrees / 2
        var angle = start
        while angle <= end {
            points.append(destination(from: center, bearingDegrees: angle, distanceMeters: radiusMeters).coordinate)
            angle += 5
        }
        points.append(destination(from: center, bearingDegrees: end, distanceMeters: radiusMeters).coordinate)
        points.append(center.coordinate)
        return points
    }

    static func sectorAreaKm2(radiusMeters: Double, beamDegrees: Double) -> Double {
        let rKm = radiusMeters / 1000
        return 0.5 * rKm * rKm * (beamDegrees * .pi / 180)
    }

    static func zoneEstimate(radiusMeters: Double) -> String {
        switch radiusMeters {
        case ...300: return "Kota sangat padat"
        case ...650: return "Kota padat"
        case ...1200: return "Perkotaan"
        case ...3000: return "Pinggiran kota"
        default: return "Pedesaan"
        }
    }
}

// MARK: - Device profile

/// One phone: this device, or the user's other device.
/// The phone number is a manual label only. iOS does not expose the SIM
/// phone number or the serving Cell ID to third-party apps, so both the
/// number and the cell identifiers are typed in by the user (from Field Test).
struct DeviceProfile: Identifiable, Equatable {
    let id = UUID()
    var label: String
    var phoneNumber: String
    var mcc: String
    var mnc: String
    var tac: String
    var cellId: String
    var enbId: String
    var sectorId: String
    var radio: String
    var tower: GeoPoint?
    var towerRange: Double?
    var towerSamples: Int?
    var devicePoint: GeoPoint?
    var azimuth: Double
    var radius: Double
    var beam: Double
    var lastNote: String?

    static func thisDevice() -> DeviceProfile {
        DeviceProfile(
            label: "Device ini",
            phoneNumber: "",
            mcc: "510",
            mnc: "10",
            tac: "",
            cellId: "",
            enbId: "",
            sectorId: "",
            radio: "LTE",
            tower: GeoPoint(lat: 1.11878, lon: 104.07259),
            towerRange: 620,
            towerSamples: nil,
            devicePoint: GeoMath.destination(from: GeoPoint(lat: 1.11878, lon: 104.07259), bearingDegrees: 175, distanceMeters: 534),
            azimuth: 175,
            radius: 620,
            beam: 90,
            lastNote: "Contoh dari foto: tower Belian, Batam."
        )
    }

    static func otherDevice() -> DeviceProfile {
        DeviceProfile(
            label: "Device satunya lagi",
            phoneNumber: "",
            mcc: "510",
            mnc: "10",
            tac: "",
            cellId: "",
            enbId: "",
            sectorId: "",
            radio: "LTE",
            tower: nil,
            towerRange: nil,
            towerSamples: nil,
            devicePoint: nil,
            azimuth: 175,
            radius: 620,
            beam: 90,
            lastNote: nil
        )
    }

    /// ECI = eNB * 256 + sector, for LTE cells reported as eNB + sector.
    var computedCellId: String {
        if let enb = Int(enbId), let sector = Int(sectorId) {
            return String(enb * 256 + sector)
        }
        return cellId
    }
}
