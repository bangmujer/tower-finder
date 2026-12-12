import CoreLocation
import MapKit
import SwiftUI

struct ContentView: View {
    @StateObject private var model = FinderModel()
    @StateObject private var locationManager = LocationManager()
    @State private var cameraPosition = MapCameraPosition.region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 1.11878, longitude: 104.07259),
            span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
        )
    )
    @State private var nearbyMncSelection = 10
    @State private var showingFieldTest = false

    private let radios = ["LTE", "NR", "UMTS", "GSM"]

    var body: some View {
        VStack(spacing: 0) {
            Picker("Device", selection: $model.activeIndex) {
                ForEach(Array(model.profiles.enumerated()), id: \.offset) { index, profile in
                    Text(profileLabel(for: index, profile: profile)).tag(index)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.top, 8)

            mapView
                .frame(height: 330)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(12)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    statusCard
                    statsGrid
                    profileCard
                    cellForm
                    nearbySection
                    sectorControls
                    fieldTestCard
                    attributionText
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 24)
            }
        }
    }

    private func profileLabel(for index: Int, profile: DeviceProfile) -> String {
        if index == 0 { return "Device ini" }
        return "Device satunya"
    }

    // MARK: - Map

    private var mapView: some View {
        MapReader { proxy in
            Map(position: $cameraPosition) {
                ForEach(Array(model.profiles.enumerated()), id: \.element.id) { index, profile in
                    Group {
                        if let tower = profile.tower {
                            MapCircle(center: tower.coordinate, radius: profile.radius)
                                .foregroundStyle((index == 0 ? Color.cyan : Color.orange).opacity(0.08))
                                .stroke(index == 0 ? .cyan : .orange, lineWidth: 2)
                            MapPolygon(coordinates: GeoMath.sectorPolygon(
                                center: tower,
                                radiusMeters: profile.radius,
                                azimuthDegrees: profile.azimuth,
                                beamDegrees: profile.beam
                            ))
                            .foregroundStyle((index == 0 ? Color.cyan : Color.orange).opacity(0.20))
                            .stroke(index == 0 ? .cyan : .orange, lineWidth: 1)
                            Annotation(profile.label, coordinate: tower.coordinate) {
                                towerMarker(color: index == 0 ? .red : .orange)
                            }
                        }
                        if let device = profile.devicePoint {
                            Annotation("\(profile.label) (device)", coordinate: device.coordinate) {
                                deviceMarker(color: index == 0 ? .blue : .purple)
                            }
                        }
                    }
                }
                ForEach(model.nearby) { cell in
                    Annotation("", coordinate: cell.point.coordinate) {
                        Circle()
                            .fill(.yellow)
                            .frame(width: 12, height: 12)
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                    }
                }
            }
            .mapStyle(.imagery)
            .onTapGesture { position in
                if let coordinate = proxy.convert(position, from: .local) {
                    model.profiles[model.activeIndex].devicePoint = GeoPoint(coordinate)
                    model.setStatus("Titik device \(model.active.label) dipindah ke \(coordinate.latitude), \(coordinate.longitude). Ketuk tower di daftar sekitar untuk memindahkannya.")
                }
            }
        }
    }

    private func towerMarker(color: Color) -> some View {
        ZStack {
            Circle().fill(color).frame(width: 34, height: 34)
                .overlay(Circle().stroke(.white, lineWidth: 3))
            Image(systemName: "antenna.radiowaves.left.and.right")
                .foregroundStyle(.white).font(.system(size: 15, weight: .bold))
        }
    }

    private func deviceMarker(color: Color) -> some View {
        ZStack {
            Circle().fill(color).frame(width: 28, height: 28)
                .overlay(Circle().stroke(.white, lineWidth: 3))
            Image(systemName: "iphone")
                .foregroundStyle(.white).font(.system(size: 13, weight: .bold))
        }
    }

    // MARK: - Status + stats

    private var statusCard: some View {
        Text(model.statusMessage)
            .font(.footnote)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(model.statusIsError ? Color.red.opacity(0.12) : Color.green.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var statsGrid: some View {
        let profile = model.active
        let distanceText: String = {
            guard let tower = profile.tower, let device = profile.devicePoint else { return "—" }
            let d = GeoMath.distanceMeters(from: tower, to: device)
            let b = GeoMath.bearingDegrees(from: tower, to: device)
            return "\(Int(d)) m · \(Int(b))°"
        }()
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            statCell(title: "TOWER LAT", value: profile.tower.map { String(format: "%.5f", $0.lat) } ?? "—")
            statCell(title: "TOWER LON", value: profile.tower.map { String(format: "%.5f", $0.lon) } ?? "—")
            statCell(title: "AZIMUTH", value: "\(Int(profile.azimuth))°")
            statCell(title: "RADIUS", value: "\(Int(profile.radius)) m")
            statCell(title: "LUAS SEKTOR", value: String(format: "%.2f km²", GeoMath.sectorAreaKm2(radiusMeters: profile.radius, beamDegrees: profile.beam)))
            statCell(title: "ZONA", value: GeoMath.zoneEstimate(radiusMeters: profile.radius))
            statCell(title: "JARAK DEVICE", value: distanceText)
            statCell(title: "RANGE / SAMPLE", value: profile.towerRange.map { "\(Int($0)) m" } ?? "—")
            TimelineView(.periodic(from: Date(), by: 1)) { timeline in
                statCell(title: "WAKTU WIB", value: wibTime(from: timeline.date))
            }
        }
    }

    private func wibTime(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "id_ID")
        formatter.timeZone = TimeZone(identifier: "Asia/Jakarta")
        formatter.dateFormat = "HH.mm"
        return "\(formatter.string(from: date)) WIB"
    }

    private func statCell(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.subheadline).fontWeight(.semibold).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Profile + cell form

    private var profileCard: some View {
        let binding = $model.profiles[model.activeIndex]
        return VStack(alignment: .leading, spacing: 8) {
            Text(model.active.label).font(.headline)
            TextField("Nama device (opsional)", text: binding.label)
                .textFieldStyle(.roundedBorder)
            TextField("Nomor HP (diketik manual)", text: binding.phoneNumber)
                .keyboardType(.phonePad)
                .textFieldStyle(.roundedBorder)
            Text("Nomor HP tidak bisa dibaca otomatis dari SIM di iOS. Kolom ini cuma label, supaya tower device ini dan device satunya lagi tidak tertukar.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if let note = model.active.lastNote {
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var cellForm: some View {
        let binding = $model.profiles[model.activeIndex]
        return VStack(alignment: .leading, spacing: 10) {
            Text("Data seluler (dari Field Test)").font(.headline)
            Text("Di iPhone, app tidak bisa membaca Cell ID otomatis. Dial *3001#12345#*, buka Serving Cell Info, lalu salin angkanya ke sini.")
                .font(.caption)
                .foregroundStyle(.secondary)

            SecureField("API key OpenCellID", text: $model.apiKey)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            Text("Key hanya dikirim dari HP ini langsung ke opencellid.org, dan hanya dipakai untuk lookup cell persis. Daftar gratis di opencellid.org (1.000 request/hari).")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                labeledField("MCC", text: binding.mcc, keyboard: .numberPad)
                labeledField("MNC", text: binding.mnc, keyboard: .numberPad)
            }
            HStack {
                labeledField("TAC / LAC", text: binding.tac, keyboard: .numberPad)
                labeledField("Cell ID / ECI", text: binding.cellId, keyboard: .numberPad)
            }
            HStack {
                labeledField("eNB ID (opsional)", text: binding.enbId, keyboard: .numberPad)
                labeledField("Sektor (opsional)", text: binding.sectorId, keyboard: .numberPad)
            }
            if !binding.enbId.wrappedValue.isEmpty, !binding.sectorId.wrappedValue.isEmpty {
                Text("ECI terhitung: \(model.active.computedCellId)  (eNB × 256 + sektor)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Picker("Radio", selection: binding.radio) {
                ForEach(radios, id: \.self) { Text($0) }
            }
            .pickerStyle(.segmented)

            Button {
                Task { await model.lookupExact() }
            } label: {
                Text(model.isLoading ? "Mencari…" : "Cari tower dari Cell ID")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.isLoading)

            Button {
                if model.activeIndex == 0 {
                    locationManager.requestLocation()
                    if let location = locationManager.lastLocation {
                        model.profiles[0].devicePoint = GeoPoint(location.coordinate)
                        cameraPosition = .region(MKCoordinateRegion(
                            center: location.coordinate,
                            span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
                        ))
                        model.setStatus("Lokasi GPS dipakai sebagai titik Device ini.")
                    } else {
                        model.setStatus("GPS belum dapat lokasi. Izinkan akses lokasi, lalu tekan lagi, atau ketuk peta.", isError: true)
                    }
                }
            } label: {
                Text("Pakai GPS HP ini")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(model.activeIndex != 0)
            if model.activeIndex != 0 {
                Text("GPS hanya untuk Device ini. Titik device satunya lagi diatur lewat ketukan di peta, sesuai posisi HP itu saat datanya diambil.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if locationManager.denied {
                Text("Akses lokasi ditolak. Aktifkan di Pengaturan > Privasi > Lokasi untuk app ini.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private func labeledField(_ title: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            TextField(title, text: text)
                .keyboardType(keyboard)
                .textFieldStyle(.roundedBorder)
        }
    }

    // MARK: - Nearby + sector

    private var nearbySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Tower di sekitar device (tanpa key)").font(.headline)
            Picker("Operator", selection: $nearbyMncSelection) {
                Text("Semua (510)").tag(-1)
                Text("Telkomsel (10)").tag(10)
                Text("Indosat (1)").tag(1)
                Text("XL (11)").tag(11)
                Text("Tri (89)").tag(89)
                Text("Smartfren (9)").tag(9)
            }
            .pickerStyle(.segmented)
            Button {
                model.mncFilter = nearbyMncSelection == -1 ? nil : nearbyMncSelection
                Task { await model.searchNearby() }
            } label: {
                Text(model.isLoading ? "Mencari…" : "Cari di sekitar device")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(model.isLoading)

            if !model.nearby.isEmpty {
                let center = model.active.devicePoint ?? model.active.tower
                ForEach(model.nearby.prefix(20)) { cell in
                    Button {
                        model.selectNearby(cell)
                        if let tower = model.active.tower {
                            cameraPosition = .region(MKCoordinateRegion(
                                center: tower.coordinate,
                                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
                            ))
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(cell.radio) · TAC \(cell.area) · \(cell.mcc)-\(cell.mnc)")
                                    .font(.subheadline).fontWeight(.semibold)
                                Text(String(format: "%.5f, %.5f", cell.point.lat, cell.point.lon))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let c = center {
                                Text("\(Int(GeoMath.distanceMeters(from: c, to: cell.point))) m")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Text(cell.updatedYear.map(String.init) ?? "?")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    Divider()
                }
                Text("Tahun di kanan adalah tahun terakhir data cell itu diperbarui di OpenCellID. Data lama tetap ditampilkan, tapi posisinya bisa sudah tidak akurat.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var sectorControls: some View {
        let binding = $model.profiles[model.activeIndex]
        return VStack(alignment: .leading, spacing: 10) {
            Text("Sektor (seperti di foto)").font(.headline)
            Text("Azimuth: \(Int(model.active.azimuth))°")
            Slider(value: binding.azimuth, in: 0...359, step: 1)
            Text("Radius: \(Int(model.active.radius)) m")
            Slider(value: binding.radius, in: 100...5000, step: 10)
            Text("Lebar sektor: \(Int(model.active.beam))°")
            Slider(value: binding.beam, in: 30...180, step: 5)
            Text("Ketuk peta untuk memindahkan titik device. Azimuth tidak ada di database OpenCellID, jadi diatur manual di sini.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if model.profiles[1].tower != nil, let otherTower = model.profiles[1].tower,
               let thisTower = model.profiles[0].tower {
                let d = GeoMath.distanceMeters(from: thisTower, to: otherTower)
                Text("Jarak antar tower kedua device: \(Int(d)) m.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var fieldTestCard: some View {
        DisclosureGroup("Cara ambil data di iPhone (Field Test)", isExpanded: $showingFieldTest) {
            VStack(alignment: .leading, spacing: 6) {
                Text("1. Buka app Telepon, dial *3001#12345#*, lalu Call.")
                Text("2. Cari Serving Cell Info / LTE / 5G NR, atau menu All Metrics.")
                Text("3. Catat TAC, Cell ID / ECI, band, dan RSRP.")
                Text("4. Kalau yang tampil eNB ID + nomor sektor, isi kolom eNB dan sektor di atas, ECI dihitung otomatis.")
                Text("5. PLMN Telkomsel biasanya 510-10. Kalau TAC/Cell ID kosong, iOS atau carrier tidak menampilkannya di HP itu.")
                Text("6. Untuk device satunya lagi, lakukan langkah yang sama di HP itu, lalu isi datanya di tab Device satunya di app ini. App ini tidak bisa membaca HP lain dari jarak jauh.")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var attributionText: some View {
        Text("Sumber data tower: OpenCellID, CC BY-SA 4.0. Posisi tower adalah perkiraan komunitas, bukan data resmi operator. Peta: Apple Maps (satelit).")
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}
