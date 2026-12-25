import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedTab = 0
    @State private var showSearch = false
    @State private var showSettings = false
    @State private var showGPXPicker = false

    var body: some View {
        TabView(selection: $selectedTab) {
            // TAB 1: Map & Navigation
            ZStack(alignment: .top) {
                OsmMapView { coord in
                    let pin = SavedPlace(
                        name: "Pin Peta",
                        subtitle: String(format: "%.5f, %.5f", coord.latitude, coord.longitude),
                        coordinate: coord
                    )
                    appState.selectDestination(pin)
                }
                .ignoresSafeArea(edges: .top)

                VStack(spacing: 10) {
                    if appState.isNavigating {
                        ActiveNavHUDView()
                            .padding(.horizontal, 12)
                    } else {
                        topFloatingBar
                            .padding(.horizontal, 14)
                    }

                    if let sos = appState.sosBannerText {
                        HStack {
                            Image(systemName: "sos.circle.fill").foregroundColor(.white)
                            Text(sos).font(.caption.bold()).foregroundColor(.white)
                            Spacer()
                            Button("Tutup") { appState.sosBannerText = nil }
                                .font(.caption.bold())
                                .foregroundColor(.yellow)
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.red))
                        .padding(.horizontal, 14)
                    }

                    Spacer()

                    if !appState.isNavigating && !appState.candidateRoutes.isEmpty {
                        RoutePreviewSheet()
                            .padding(.horizontal, 12)
                            .padding(.bottom, 10)
                    }
                }
                .padding(.top, 8)
            }
            .tabItem { Label("Peta", systemImage: "map.fill") }
            .tag(0)

            // TAB 2: Watch GT 5 Dashboard
            WatchDashboardView()
                .tabItem { Label("Watch GT 5", systemImage: "applewatch") }
                .tag(1)

            // TAB 3: Saved Places & GPX Trips
            SavedPlacesView(onSelectPlace: { place in
                appState.selectDestination(place)
                selectedTab = 0
            })
            .tabItem { Label("Tersimpan", systemImage: "bookmark.fill") }
            .tag(2)

            // TAB 4: Settings & Offline Maps
            SettingsView()
                .tabItem { Label("Pengaturan", systemImage: "gearshape.fill") }
                .tag(3)
        }
        .tint(Color(red: 0.0, green: 0.90, blue: 1.0))
        .sheet(isPresented: $showSearch) {
            SearchSheetView()
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack { SettingsView() }
        }
    }

    private var topFloatingBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button { showSearch = true } label: {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.cyan)
                        Text(appState.destinationPlace?.name ?? "Cari tujuan di OpenStreetMap...")
                            .foregroundColor(appState.destinationPlace == nil ? .secondary : .primary)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                }

                // Weather badge
                if let w = appState.weatherInfo {
                    VStack(spacing: 1) {
                        Image(systemName: w.sfSymbol)
                            .font(.caption.bold())
                            .foregroundColor(w.isRainAlert ? .cyan : .yellow)
                        Text("\(Int(w.tempC.rounded()))°")
                            .font(.caption2.bold())
                    }
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }

            // Quick shortcuts row
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    shortcutChip(icon: "house.fill", title: "Rumah") {
                        if let home = appState.store.home {
                            appState.selectDestination(home)
                        } else { showSearch = true }
                    }
                    shortcutChip(icon: "building.2.fill", title: "Kantor") {
                        if let work = appState.store.work {
                            appState.selectDestination(work)
                        } else { showSearch = true }
                    }
                    shortcutChip(icon: "play.circle.fill", title: "Demo Jakarta") {
                        appState.loadJakartaDemoRoute()
                    }
                    shortcutChip(icon: appState.watchBridge.isConnected ? "checkmark.circle.fill" : "antenna.radiowaves.left.and.right",
                                 title: appState.watchBridge.isConnected ? "GT 5 Aktif" : "Hubungkan GT 5") {
                        selectedTab = 1
                    }
                }
            }
        }
    }

    private func shortcutChip(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.caption)
                Text(title).font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
        }
        .foregroundColor(.primary)
    }
}
