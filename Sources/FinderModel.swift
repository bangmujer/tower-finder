import Foundation

@MainActor
final class FinderModel: ObservableObject {
    @Published var profiles: [DeviceProfile] = [.thisDevice(), .otherDevice()]
    @Published var activeIndex = 0
    @Published var apiKey = ""
    @Published var statusMessage = "Contoh dari foto sudah dimuat untuk Device ini. Ambil data Field Test, lalu cari tower benerannya."
    @Published var statusIsError = false
    @Published var isLoading = false
    @Published var nearby: [NearbyCell] = []
    @Published var mncFilter: Int? = 10

    var active: DeviceProfile {
        profiles[activeIndex]
    }

    func setStatus(_ message: String, isError: Bool = false) {
        statusMessage = message
        statusIsError = isError
    }

    func lookupExact() async {
        let profile = profiles[activeIndex]
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            setStatus("Isi API key OpenCellID dulu. Tanpa key, endpoint /cell/get menolak (401). Key gratis, daftar di opencellid.org.", isError: true)
            return
        }
        guard !profile.tac.isEmpty, !profile.computedCellId.isEmpty else {
            setStatus("Isi TAC dan Cell ID dulu dari Field Test untuk \(profile.label).", isError: true)
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await OpenCellIDClient.lookupExact(
                apiKey: key,
                mcc: profile.mcc,
                mnc: profile.mnc,
                tac: profile.tac,
                cellId: profile.computedCellId,
                radio: profile.radio
            )
            guard let lat = result.lat, let lon = result.lon else { return }
            profiles[activeIndex].tower = GeoPoint(lat: lat, lon: lon)
            profiles[activeIndex].towerRange = result.range.map(Double.init)
            profiles[activeIndex].towerSamples = result.samples
            if let range = result.range, range > 0 {
                profiles[activeIndex].radius = min(5000, max(100, Double(range)))
            }
            profiles[activeIndex].lastNote = "Ketemu di OpenCellID (\(result.radio ?? profile.radio)). Radius diset dari range database."
            setStatus("Ketemu! Tower \(profile.label) di \(lat), \(lon). Azimuth tetap manual, OpenCellID tidak menyimpan azimuth.")
        } catch {
            setStatus("Tidak ketemu: \(error.localizedDescription)", isError: true)
        }
    }

    func searchNearby() async {
        guard let center = profiles[activeIndex].devicePoint ?? profiles[activeIndex].tower else {
            setStatus("Taruh dulu titik device di peta (ketuk peta), baru cari tower di sekitarnya.", isError: true)
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let cells = try await OpenCellIDClient.nearbyCells(center: center, mncFilter: mncFilter)
            nearby = cells
            if cells.isEmpty {
                setStatus("Tidak ada tower operator itu di kotak ini (data komunitas, bisa kosong padahal tower fisik ada).", isError: true)
            } else {
                setStatus("Ketemu \(cells.count) cell di sekitar titik ini. Ketuk salah satu untuk jadikan tower \(profiles[activeIndex].label).")
            }
        } catch {
            setStatus("Gagal ambil data sekitar: \(error.localizedDescription)", isError: true)
        }
    }

    func selectNearby(_ cell: NearbyCell) {
        profiles[activeIndex].tower = cell.point
        profiles[activeIndex].towerRange = Double(cell.range)
        profiles[activeIndex].towerSamples = cell.samples
        if cell.range > 0 {
            profiles[activeIndex].radius = min(5000, max(100, Double(cell.range)))
        }
        profiles[activeIndex].lastNote = "Dipilih dari pencarian sekitar (\(cell.radio), TAC \(cell.area)). Posisi perkiraan komunitas."
        setStatus("Tower dipilih: \(cell.radio), TAC \(cell.area). Ini posisi perkiraan komunitas, bukan posisi resmi operator.")
    }
}
