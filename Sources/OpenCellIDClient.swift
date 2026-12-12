import Foundation

// MARK: - OpenCellID client
//
// Exact cell lookup: GET https://opencellid.org/cell/get
//   ?key=&mcc=&mnc=&lac=&cellid=&radio=&format=json
// Free key from opencellid.org, 1,000 request credits/day.
// Nearby cells (no key, community data, no cell IDs in the response):
//   GET https://www.opencellid.org/ajax/getCells.php
//   ?bbox=minLon,minLat,maxLon,maxLat
// Positions are community estimates, not carrier-surveyed coordinates.

struct ExactCellResult: Decodable {
    let lat: Double?
    let lon: Double?
    let range: Int?
    let samples: Int?
    let radio: String?
    let message: String?
    let error: String?
}

struct NearbyCell: Identifiable, Equatable {
    let id = UUID()
    var point: GeoPoint
    var radio: String
    var mcc: Int
    var mnc: Int
    var area: Int
    var samples: Int
    var range: Int
    var updatedYear: Int?
}

private struct GeoJSONResponse: Decodable {
    struct Feature: Decodable {
        struct Geometry: Decodable {
            let coordinates: [Double]
        }
        struct Properties: Decodable {
            let radio: String?
            let mcc: Int?
            let net: Int?
            let area: Int?
            let samples: Int?
            let range: Int?
            let updated: Int?
        }
        let geometry: Geometry
        let properties: Properties
    }
    let features: [Feature]
}

enum OpenCellIDClient {
    static func lookupExact(
        apiKey: String,
        mcc: String,
        mnc: String,
        tac: String,
        cellId: String,
        radio: String
    ) async throws -> ExactCellResult {
        var components = URLComponents(string: "https://opencellid.org/cell/get")!
        components.queryItems = [
            URLQueryItem(name: "key", value: apiKey),
            URLQueryItem(name: "mcc", value: mcc),
            URLQueryItem(name: "mnc", value: mnc),
            URLQueryItem(name: "lac", value: tac),
            URLQueryItem(name: "cellid", value: cellId),
            URLQueryItem(name: "radio", value: radio),
            URLQueryItem(name: "format", value: "json"),
        ]
        guard let url = components.url else { throw URLError(.badURL) }
        let (data, _) = try await URLSession.shared.data(from: url)
        let result = try JSONDecoder().decode(ExactCellResult.self, from: data)
        if let error = result.error, !error.isEmpty {
            throw NSError(domain: "OpenCellID", code: 2, userInfo: [NSLocalizedDescriptionKey: error])
        }
        guard result.lat != nil, result.lon != nil else {
            throw NSError(
                domain: "OpenCellID",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "Cell tidak ditemukan di database OpenCellID. Cek lagi TAC/Cell ID, atau cell ini belum pernah teramati komunitas."]
            )
        }
        return result
    }

    static func nearbyCells(center: GeoPoint, halfSpanDegrees: Double = 0.011, mncFilter: Int?) async throws -> [NearbyCell] {
        let dLon = halfSpanDegrees / max(0.2, cos(center.lat * .pi / 180))
        let bbox = "\(center.lon - dLon),\(center.lat - halfSpanDegrees),\(center.lon + dLon),\(center.lat + halfSpanDegrees)"
        var components = URLComponents(string: "https://www.opencellid.org/ajax/getCells.php")!
        components.queryItems = [URLQueryItem(name: "bbox", value: bbox)]
        guard let url = components.url else { throw URLError(.badURL) }
        let (data, _) = try await URLSession.shared.data(from: url)
        let decoded = try JSONDecoder().decode(GeoJSONResponse.self, from: data)
        var cells: [NearbyCell] = []
        for feature in decoded.features {
            guard feature.geometry.coordinates.count >= 2 else { continue }
            let props = feature.properties
            let mcc = props.mcc ?? 0
            guard mcc == 510 else { continue }
            if let filter = mncFilter, let net = props.net, net != filter { continue }
            let point = GeoPoint(lat: feature.geometry.coordinates[1], lon: feature.geometry.coordinates[0])
            let year: Int? = {
                guard let updated = props.updated else { return nil }
                return Calendar(identifier: .gregorian).component(.year, from: Date(timeIntervalSince1970: TimeInterval(updated)))
            }()
            cells.append(NearbyCell(
                point: point,
                radio: props.radio ?? "?",
                mcc: mcc,
                mnc: props.net ?? 0,
                area: props.area ?? 0,
                samples: props.samples ?? 0,
                range: props.range ?? 0,
                updatedYear: year
            ))
        }
        cells.sort { GeoMath.distanceMeters(from: center, to: $0.point) < GeoMath.distanceMeters(from: center, to: $1.point) }
        return cells
    }
}
