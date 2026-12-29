import CoreLocation
import MapKit
import SwiftUI

struct QuitoTrafficMapView: View {
    @Environment(NewsStore.self) private var store

    var isEmbeddedInSplit: Bool = true
    var onDismissSheet: (() -> Void)? = nil

    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: QuitoLocationService.defaultQuitoCoordinate,
            latitudinalMeters: 16_000,
            longitudinalMeters: 16_000
        )
    )
    @State private var selectedAlert: QuitoTrafficAlert?
    @State private var safariURL: URL?

    private var locationService: QuitoLocationService { QuitoLocationService.shared }
    private var mobility: QuitoMobilityManager { QuitoMobilityManager.shared }

    var body: some View {
        let alerts = store.quitoFeed?.trafficAlerts ?? []
        let activeRoute = mobility.selectedRoute

        ZStack {
            Map(position: $cameraPosition) {
                UserAnnotation()

                ForEach(mobility.savedPlaces) { place in
                    Annotation(place.name, coordinate: place.coordinate) {
                        ZStack {
                            Circle()
                                .fill(activeRoute?.place.id == place.id ? EditorialTheme.crimson : Color.blue)
                                .frame(width: 30, height: 30)
                                .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                            Image(systemName: place.icon)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }

                if let activeRoute {
                    MapPolyline(activeRoute.route.polyline)
                        .stroke(Color.blue.opacity(0.28), lineWidth: 10)
                    MapPolyline(activeRoute.route.polyline)
                        .stroke(Color.blue, lineWidth: 5)
                }

                ForEach(alerts) { alert in
                    Annotation(alert.corridor, coordinate: alert.coordinate) {
                        Button {
                            withAnimation(.snappy(duration: 0.2)) {
                                selectedAlert = (selectedAlert?.id == alert.id) ? nil : alert
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill((alert.isHighSeverity ? EditorialTheme.crimson : Color.orange).opacity(0.24))
                                    .frame(width: 36, height: 36)
                                Circle()
                                    .fill(alert.isHighSeverity ? EditorialTheme.crimson : Color.orange)
                                    .frame(width: 24, height: 24)
                                    .overlay(Circle().stroke(.white, lineWidth: 2))
                                Image(systemName: "exclamationmark")
                                    .font(.system(size: 11, weight: .black))
                                    .foregroundStyle(.white)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic, showsTraffic: true))
            .mapControls {
                MapCompass()
            }

            // Top Floating Status Pill (respecting Duo right-edge safe space)
            VStack {
                HStack(spacing: 8) {
                    if let onDismissSheet {
                        Button(action: onDismissSheet) {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.primary)
                                .frame(width: 34, height: 34)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("TRÁFICO EN VIVO · QUITO")
                                .font(.system(size: 9.5, weight: .heavy))
                                .tracking(0.6)
                                .foregroundStyle(EditorialTheme.crimson)

                            if let activeRoute {
                                Text("Hacia \(activeRoute.place.name) · \(activeRoute.expectedMinutes) min")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            } else if mobility.savedPlaces.isEmpty {
                                Text("Agrega Casa u Oficina para monitorear rutas")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            } else {
                                Text("Mapa vial de \(locationService.locationLabel)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            }
                        }

                        Spacer(minLength: 4)

                        if let activeRoute {
                            Text(activeRoute.severity.rawValue)
                                .font(.system(size: 10, weight: .heavy))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(severityColor(activeRoute.severity), in: Capsule())
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(0.10), radius: 10, y: 4)

                    Button {
                        recenterOnUserGPS()
                    } label: {
                        Image(systemName: "location.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(EditorialTheme.crimson)
                            .frame(width: 34, height: 34)
                            .background(.ultraThinMaterial, in: Circle())
                            .shadow(color: .black.opacity(0.10), radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 12)
                .padding(.leading, 12)
                .padding(.trailing, isEmbeddedInSplit ? 14 : 12)

                Spacer()

                // Bottom Floating Card: Selected Incident Alert OR Active Route Navigation Bar
                if let alert = selectedAlert {
                    incidentCard(alert)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 14)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if let activeRoute {
                    routeActionCard(activeRoute, totalAlerts: alerts.count)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 14)
                } else if !alerts.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(EditorialTheme.crimson)
                        Text("\(alerts.count) alertas viales en Quito · Toca un pin rojo para ver detalle")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                        Spacer()
                    }
                    .padding(12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.horizontal, 12)
                    .padding(.bottom, 14)
                }
            }
        }
        .onAppear {
            focusCamera(on: mobility.selectedRoute)
        }
        .onChange(of: mobility.selectedPlaceID) { _, _ in
            focusCamera(on: mobility.selectedRoute)
        }
        .onChange(of: mobility.activeRoutes.count) { _, _ in
            focusCamera(on: mobility.selectedRoute)
        }
        .sheet(item: $safariURL) { url in
            SafariReaderView(url: url)
                .ignoresSafeArea()
        }
    }

    private func incidentCard(_ alert: QuitoTrafficAlert) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ALERTA VIAL · \(alert.corridor.uppercased())")
                        .font(.system(size: 10, weight: .heavy))
                        .tracking(0.5)
                        .foregroundStyle(alert.isHighSeverity ? EditorialTheme.crimson : .orange)
                    Text(alert.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(alert.sourceName) · \(alert.relativeTimeText)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 6)
                Button {
                    withAnimation(.snappy(duration: 0.2)) { selectedAlert = nil }
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .background(Color(uiColor: .tertiarySystemFill), in: Circle())
                }
                .buttonStyle(.plain)
            }

            if let url = alert.resolvedURL {
                Button {
                    safariURL = url
                } label: {
                    Label("Leer reporte completo", systemImage: "safari")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(EditorialTheme.crimson, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.14), radius: 12, y: 4)
    }

    private func routeActionCard(_ active: ComputedPlaceRoute, totalAlerts: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let firstAlert = active.matchedAlerts.first {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(EditorialTheme.crimson)
                    Text("Alerta en tu ruta (\(firstAlert.corridor)): \(firstAlert.title)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(EditorialTheme.crimson)
                        .lineLimit(2)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(EditorialTheme.crimsonSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(active.primaryRoadSummary) · \(String(format: "%.1f km", active.distanceKm))")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(totalAlerts > 0 ? "\(totalAlerts) alertas viales en Quito" : "Tráfico en vivo de Apple Maps")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 4)

                Button {
                    openInAppleMaps(place: active.place)
                } label: {
                    Label("Maps", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    openInWaze(place: active.place)
                } label: {
                    Text("Waze")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(13)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.14), radius: 12, y: 4)
    }

    private func recenterOnUserGPS() {
        locationService.refreshOneShot()
        withAnimation(.easeInOut(duration: 0.45)) {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: locationService.currentCoordinate,
                    latitudinalMeters: 6_500,
                    longitudinalMeters: 6_500
                )
            )
        }
    }

    private func focusCamera(on route: ComputedPlaceRoute?) {
        if let route {
            let rect = route.route.polyline.boundingMapRect
            let padded = rect.insetBy(dx: -rect.size.width * 0.25 - 800, dy: -rect.size.height * 0.25 - 800)
            withAnimation(.easeInOut(duration: 0.45)) {
                cameraPosition = .rect(padded)
            }
        } else {
            let center = locationService.currentCoordinate
            withAnimation(.easeInOut(duration: 0.45)) {
                cameraPosition = .region(
                    MKCoordinateRegion(center: center, latitudinalMeters: 14_000, longitudinalMeters: 14_000)
                )
            }
        }
    }

    private func severityColor(_ severity: RouteTrafficSeverity) -> Color {
        switch severity {
        case .fluid: return .green
        case .moderate: return .orange
        case .heavy: return EditorialTheme.crimson
        }
    }

    private func openInAppleMaps(place: SavedKeyPlace) {
        let dest = MKMapItem(location: place.location, address: nil)
        dest.name = place.name
        dest.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }

    private func openInWaze(place: SavedKeyPlace) {
        let wazeStr = "waze://?ll=\(place.latitude),\(place.longitude)&navigate=yes"
        let webStr = "https://waze.com/ul?ll=\(place.latitude),\(place.longitude)&navigate=yes"
        guard let wazeURL = URL(string: wazeStr) else { return }
        UIApplication.shared.open(wazeURL, options: [:]) { opened in
            if !opened, let webURL = URL(string: webStr) {
                UIApplication.shared.open(webURL)
            }
        }
    }
}
