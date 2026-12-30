import CoreLocation
import MapKit
import SwiftUI

struct QuitoView: View {
    @Environment(NewsStore.self) private var store

    var isSplitMode: Bool
    var onOpenSettings: () -> Void

    @State private var showAddPlace = false
    @State private var showExpandedForecast = false
    @State private var showCompactMapSheet = false
    @State private var safariURL: URL?

    private var locationService: QuitoLocationService { QuitoLocationService.shared }
    private var weatherService: OpenMeteoService { OpenMeteoService.shared }
    private var picoEngine: PicoYPlacaEngine { PicoYPlacaEngine.shared }
    private var mobility: QuitoMobilityManager { QuitoMobilityManager.shared }

    private static let epmapsURL = URL(string: "https://www.aguaquito.gob.ec/")!
    private static let eeqURL = URL(string: "https://www.eeq.com.ec/")!

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                headerRow
                weatherCard
                picoYPlacaCard
                keyPlacesCard
                municipalServicesCard
            }
            .padding(.horizontal, isSplitMode ? 14 : 16)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(EditorialTheme.pageBackground)
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .refreshable {
            await refreshAllQuitoData()
        }
        .task {
            locationService.startAndRequestIfNeeded()
            await weatherService.refreshIfNeeded(for: locationService.currentCoordinate)
            await mobility.refreshActiveRoutes(
                from: locationService.currentLocation,
                trafficAlerts: store.effectiveQuitoTrafficAlerts
            )
        }
        .onChange(of: locationService.currentCoordinate.latitude) { _, _ in
            Task {
                await weatherService.refreshIfNeeded(for: locationService.currentCoordinate)
                await mobility.refreshActiveRoutes(
                    from: locationService.currentLocation,
                    trafficAlerts: store.effectiveQuitoTrafficAlerts
                )
            }
        }
        .sheet(isPresented: $showAddPlace) {
            AddKeyPlaceSheet { newPlace in
                mobility.addPlace(newPlace)
                Task {
                    await mobility.refreshActiveRoutes(
                        from: locationService.currentLocation,
                        trafficAlerts: store.effectiveQuitoTrafficAlerts
                    )
                }
            }
        }
        .fullScreenCover(isPresented: $showCompactMapSheet) {
            QuitoTrafficMapView(
                isEmbeddedInSplit: false,
                onDismissSheet: { showCompactMapSheet = false }
            )
        }
        .sheet(item: $safariURL) { url in
            SafariReaderView(url: url)
                .ignoresSafeArea()
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Header (GPS Automatic)

    private var headerRow: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 0) {
                    Text("Quito")
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(.primary)
                    Text("EC")
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(EditorialTheme.crimson)
                }
                HStack(spacing: 4) {
                    Image(systemName: locationService.hasLiveGPS ? "location.fill" : "location")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(locationService.hasLiveGPS ? .blue : .secondary)
                    Text(locationService.hasLiveGPS ? locationService.locationLabel : "Quito")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Button {
                Task { await refreshAllQuitoData() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 34, height: 34)
                    .background(EditorialTheme.cardSurface, in: Circle())
            }
            .buttonStyle(.plain)

            Button(action: onOpenSettings) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 34, height: 34)
                    .background(EditorialTheme.cardSurface, in: Circle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 1. Weather Card (Open-Meteo GPS)

    private var weatherCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let snap = weatherService.snapshot {
                HStack(alignment: .center, spacing: 12) {
                    WeatherSymbolIcon(symbolName: snap.symbolName, size: 34)
                        .frame(width: 44)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(Int(round(snap.temperatureC)))°C")
                                .font(.system(size: 28, weight: .black))
                            Text(snap.conditionLabel)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Text("Sensación \(Int(round(snap.apparentTemperatureC)))° · Humedad \(snap.humidityPercent)% · Viento \(Int(round(snap.windSpeedKmh))) km/h")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 4) {
                        let uv = snap.uvCategory
                        Text("UV \(Int(round(snap.uvIndex))) · \(uv.label)")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(uv.isHigh ? .orange : .secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background((uv.isHigh ? Color.orange.opacity(0.15) : Color(uiColor: .tertiarySystemFill)), in: Capsule())
                    }
                }

                Divider().opacity(0.5)

                // Next 6 hours rain + temp mini-bars
                HStack(spacing: 6) {
                    ForEach(Array(snap.hourly.prefix(6))) { hr in
                        VStack(spacing: 4) {
                            Text(hr.hourLabel)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)

                            ZStack(alignment: .bottom) {
                                Capsule()
                                    .fill(Color.blue.opacity(0.12))
                                    .frame(width: 10, height: 26)
                                Capsule()
                                    .fill(hr.rainProbability >= 50 ? Color.blue : Color.cyan.opacity(0.7))
                                    .frame(width: 10, height: max(4, CGFloat(hr.rainProbability) * 0.26))
                            }

                            Text("\(hr.rainProbability)%")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(.blue)

                            Text("\(Int(round(hr.temperatureC)))°")
                                .font(.caption2.weight(.bold))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }

                // Expandable 5-day forecast
                Button {
                    withAnimation(.snappy(duration: 0.22)) {
                        showExpandedForecast.toggle()
                    }
                } label: {
                    HStack {
                        Text(showExpandedForecast ? "Ocultar pronóstico de 5 días" : "Ver pronóstico de 5 días")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(EditorialTheme.crimson)
                        Spacer()
                        Image(systemName: showExpandedForecast ? "chevron.up" : "chevron.down")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(EditorialTheme.crimson)
                    }
                }
                .buttonStyle(.plain)

                if showExpandedForecast {
                    VStack(spacing: 7) {
                        ForEach(snap.daily) { day in
                            HStack(spacing: 10) {
                                Text(day.dayLabel)
                                    .font(.caption.weight(.bold))
                                    .frame(width: 40, alignment: .leading)
                                WeatherSymbolIcon(
                                    symbolName: QuitoWeatherSnapshot.symbolForWMO(code: day.weatherCode, isDay: true),
                                    size: 16
                                )
                                .frame(width: 24)
                                Text("\(day.rainProbabilityMax)% lluvia")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.blue)
                                Spacer()
                                Text("\(Int(round(day.minTempC)))° / \(Int(round(day.maxTempC)))°")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.primary)
                            }
                        }
                    }
                    .padding(.top, 4)
                }
            } else {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Actualizando clima...")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            }
        }
        .padding(14)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
    }

    // MARK: - 2. Pico y Placa Card (with 100% EV Exemption!)

    private var picoYPlacaCard: some View {
        let status = picoEngine.evaluate()
        let digitsLabel = status.restrictedDigitsToday.isEmpty
            ? "Libre"
            : status.restrictedDigitsToday.map(String.init).joined(separator: " y ")

        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(status.isUserRestrictedToday ? EditorialTheme.crimson : .green)
                        .frame(width: 8, height: 8)
                    Text("PICO Y PLACA · \(status.dayName.uppercased()) (\(digitsLabel))")
                        .font(.system(size: 10.5, weight: .heavy))
                        .tracking(0.5)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if picoEngine.isElectricVehicle {
                    Label("EV EXENTO", systemImage: "bolt.car.fill")
                        .font(.system(size: 9.5, weight: .heavy))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.14), in: Capsule())
                } else {
                    Button {
                        picoEngine.dailyReminderEnabled.toggle()
                    } label: {
                        Label(
                            picoEngine.dailyReminderEnabled ? "Aviso activo" : "Sin aviso",
                            systemImage: picoEngine.dailyReminderEnabled ? "bell.badge.fill" : "bell.slash"
                        )
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(picoEngine.dailyReminderEnabled ? .green : .secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            (picoEngine.dailyReminderEnabled ? Color.green.opacity(0.14) : Color(uiColor: .tertiarySystemFill)),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Status Banner
            VStack(alignment: .leading, spacing: 3) {
                Text(status.headline)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(status.isUserRestrictedToday ? EditorialTheme.crimson : .green)
                Text(status.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                (status.isUserRestrictedToday ? EditorialTheme.crimsonSoft : Color.green.opacity(0.11)),
                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
            )

            // Auto Eléctrico (EV) Toggle + Digit Selector
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            picoEngine.isElectricVehicle.toggle()
                        }
                    } label: {
                        Label("Auto Eléctrico (EV)", systemImage: "bolt.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(picoEngine.isElectricVehicle ? .white : .primary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(
                                picoEngine.isElectricVehicle ? Color.green : Color(uiColor: .tertiarySystemFill),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Text(picoEngine.isElectricVehicle ? "O consulta otro dígito:" : "Tu último dígito:")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 4) {
                    ForEach(0..<10, id: \.self) { digit in
                        let selected = !picoEngine.isElectricVehicle && picoEngine.plateDigit == digit
                        Button {
                            withAnimation(.snappy(duration: 0.18)) {
                                picoEngine.isElectricVehicle = false
                                picoEngine.plateDigit = digit
                            }
                        } label: {
                            Text("\(digit)")
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(selected ? .white : .primary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 28)
                                .background(
                                    selected ? EditorialTheme.crimson : Color(uiColor: .tertiarySystemFill),
                                    in: Circle()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Bot-detected suspension notice (e.g. "No hay Pico y Placa el 31 de diciembre")
            if let notice = store.quitoFeed?.picoYPlacaNotice {
                Button {
                    if let url = notice.resolvedURL { safariURL = url }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("AVISO PRENSA · \(notice.sourceName.uppercased())")
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundStyle(.orange)
                            Text(notice.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
    }

    // MARK: - 3. Mis Lugares Clave (Smart GPS Monitoring + Push Alerts)

    private var keyPlacesCard: some View {
        let herePlace = mobility.currentPlaceAtUser(userLocation: locationService.currentLocation)

        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("MIS LUGARES CLAVE")
                    .font(.system(size: 10.5, weight: .heavy))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    mobility.routeAlertsEnabled.toggle()
                } label: {
                    Image(systemName: mobility.routeAlertsEnabled ? "bell.badge.fill" : "bell.slash")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(mobility.routeAlertsEnabled ? EditorialTheme.crimson : .secondary)
                        .frame(width: 28, height: 28)
                        .background(Color(uiColor: .tertiarySystemFill), in: Circle())
                }
                .buttonStyle(.plain)

                if !isSplitMode {
                    Button {
                        showCompactMapSheet = true
                    } label: {
                        Label("Mapa", systemImage: "map.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.blue)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.blue.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    showAddPlace = true
                } label: {
                    Label("Agregar", systemImage: "plus")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(EditorialTheme.crimson, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            if let herePlace {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                    Text("Ubicación actual: **\(herePlace.name)**")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.green.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if mobility.savedPlaces.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "house.and.flag.fill")
                        .font(.title3)
                        .foregroundStyle(EditorialTheme.crimson)
                    Text("Agrega tus lugares frecuentes")
                        .font(.subheadline.weight(.bold))
                    Text("Guarda Casa, Oficina u otros destinos para ver tiempos de viaje y alertas en tu ruta.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(14)
                .frame(maxWidth: .infinity)
                .background(Color(uiColor: .tertiarySystemFill).opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else if mobility.isCalculatingRoutes && mobility.activeRoutes.isEmpty {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Calculando tráfico...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            } else if mobility.activeRoutes.isEmpty {
                Text("Agrega otro destino frecuente para ver tiempos de viaje y alertas.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 8) {
                    ForEach(mobility.activeRoutes) { item in
                        activeRouteRow(item)
                    }
                }
            }

            // Compact chips of all saved places (for easy removal)
            if !mobility.savedPlaces.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(mobility.savedPlaces) { place in
                            HStack(spacing: 4) {
                                Image(systemName: place.icon)
                                    .font(.system(size: 10))
                                Text(place.name)
                                    .font(.caption2.weight(.semibold))
                                Button {
                                    mobility.removePlace(place.id)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
    }

    private func activeRouteRow(_ item: ComputedPlaceRoute) -> some View {
        let isSelected = mobility.selectedRoute?.place.id == item.place.id
        let badgeColor: Color = item.severity == .heavy ? EditorialTheme.crimson : (item.severity == .moderate ? .orange : .green)

        return Button {
            mobility.selectedPlaceID = item.place.id
            if !isSplitMode {
                showCompactMapSheet = true
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Image(systemName: item.place.icon)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(isSelected ? EditorialTheme.crimson : Color.blue, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hacia \(item.place.name)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text(item.primaryRoadSummary)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(item.expectedMinutes) min")
                            .font(.subheadline.weight(.black))
                            .foregroundStyle(.primary)
                        Text(item.severity.rawValue)
                            .font(.system(size: 9.5, weight: .heavy))
                            .foregroundStyle(badgeColor)
                    }
                }

                if let alert = item.matchedAlerts.first {
                    HStack(spacing: 5) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption2)
                            .foregroundStyle(EditorialTheme.crimson)
                        Text("\(alert.corridor): \(alert.title)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(EditorialTheme.crimson)
                            .lineLimit(2)
                    }
                }
            }
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? EditorialTheme.crimsonSoft.opacity(0.65) : Color(uiColor: .tertiarySystemFill).opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? EditorialTheme.crimson : .clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 4. Municipal Services Radar (Agua EPMAPS / Luz EEQ)

    private var municipalServicesCard: some View {
        let notices = store.effectiveQuitoServiceNotices

        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("SERVICIOS QUITO · AGUA Y LUZ")
                    .font(.system(size: 10.5, weight: .heavy))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("EPMAPS · EEQ")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }

            if notices.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                    Text("Sin cortes de agua o luz reportados hoy.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .tertiarySystemFill).opacity(0.6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                VStack(spacing: 8) {
                    ForEach(notices.prefix(4)) { notice in
                        Button {
                            if let url = notice.resolvedURL { safariURL = url }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(notice.isWater ? "AGUA · \(notice.provider)" : "LUZ · \(notice.provider)")
                                        .font(.system(size: 9, weight: .heavy))
                                        .foregroundStyle(notice.isWater ? .blue : .orange)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background((notice.isWater ? Color.blue : Color.orange).opacity(0.14), in: Capsule())
                                    Text("\(notice.sourceName) · \(notice.relativeTimeText)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Text(notice.title)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(2)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(uiColor: .tertiarySystemFill).opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 10) {
                Button {
                    safariURL = Self.epmapsURL
                } label: {
                    Label("Mapa EPMAPS", systemImage: "drop.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.blue)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Color.blue.opacity(0.11), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    safariURL = Self.eeqURL
                } label: {
                    Label("Portal EEQ", systemImage: "bolt.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
    }

    private func refreshAllQuitoData() async {
        locationService.refreshOneShot()
        await store.refresh()
        await weatherService.refreshIfNeeded(for: locationService.currentCoordinate, force: true)
        await mobility.refreshActiveRoutes(
            from: locationService.currentLocation,
            trafficAlerts: store.effectiveQuitoTrafficAlerts
        )
    }
}

// MARK: - Add Key Place Sheet (Apple Maps Autocomplete centered on Quito)

private struct AddKeyPlaceSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSaved: (SavedKeyPlace) -> Void

    @State private var labelName: String = "Casa"
    @State private var selectedIcon: String = "house.fill"
    @State private var isResolving = false

    private var mobility: QuitoMobilityManager { QuitoMobilityManager.shared }

    private let presets: [(label: String, icon: String)] = [
        ("Casa", "house.fill"),
        ("Oficina", "building.2.fill"),
        ("Aeropuerto", "airplane"),
        ("Gimnasio", "figure.run"),
    ]

    var body: some View {
        @Bindable var bindableMobility = mobility

        NavigationStack {
            List {
                Section("Nombre del lugar") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(presets, id: \.label) { preset in
                                let active = labelName == preset.label
                                Button {
                                    labelName = preset.label
                                    selectedIcon = preset.icon
                                } label: {
                                    Label(preset.label, systemImage: preset.icon)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(active ? .white : .primary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 7)
                                        .background(active ? EditorialTheme.crimson : Color(uiColor: .tertiarySystemFill), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    TextField("Nombre personalizado (ej. Casa, Oficina)", text: $labelName)
                }

                Section("Buscar dirección o lugar en Quito") {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Ej. Quicentro, Cumbayá, Av. República...", text: $bindableMobility.searchQuery)
                            .autocorrectionDisabled()
                        if isResolving {
                            ProgressView()
                        }
                    }

                    ForEach(mobility.searchCompletions, id: \.self) { completion in
                        Button {
                            Task {
                                isResolving = true
                                if let place = await mobility.resolveCompletion(
                                    completion,
                                    customName: labelName,
                                    icon: selectedIcon
                                ) {
                                    mobility.searchQuery = ""
                                    onSaved(place)
                                    dismiss()
                                }
                                isResolving = false
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(completion.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                if !completion.subtitle.isEmpty {
                                    Text(completion.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationTitle("Nuevo lugar clave")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        mobility.searchQuery = ""
                        dismiss()
                    }
                }
            }
        }
    }
}

/// High-contrast weather icon that never fades white clouds into white cards in Light Mode.
struct WeatherSymbolIcon: View {
    let symbolName: String
    let size: CGFloat

    private let cloudSlate = Color(red: 0.44, green: 0.52, blue: 0.62)

    var body: some View {
        Group {
            if symbolName.contains("bolt") {
                Image(systemName: symbolName)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(cloudSlate, Color.orange, Color.blue)
            } else if symbolName.contains("rain") || symbolName.contains("drizzle") || symbolName.contains("snow") {
                Image(systemName: symbolName)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(cloudSlate, Color.blue)
            } else if symbolName.contains("cloud.sun") {
                Image(systemName: symbolName)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(cloudSlate, Color.orange)
            } else if symbolName.contains("cloud.moon") {
                Image(systemName: symbolName)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(cloudSlate, Color.indigo)
            } else if symbolName.contains("sun") {
                Image(systemName: symbolName)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Color.orange)
            } else if symbolName.contains("moon") {
                Image(systemName: symbolName)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Color.indigo)
            } else {
                Image(systemName: symbolName)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(cloudSlate)
            }
        }
        .font(.system(size: size))
    }
}
