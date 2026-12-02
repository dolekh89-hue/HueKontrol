import SwiftUI

@main
struct HueKontrolApp: App {
    @State private var store = HueStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
        }
    }
}

struct RootView: View {
    @Environment(HueStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            LightsView()
                .tabItem { Label("Işıklar", systemImage: "lightbulb.fill") }
            GroupsView()
                .tabItem { Label("Odalar", systemImage: "house.fill") }
            RoutinesView()
                .tabItem { Label("Rutinler", systemImage: "sparkles") }
            SettingsView()
                .tabItem { Label("Ayarlar", systemImage: "gearshape.fill") }
        }
        .task { await store.refresh() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: Task { await store.refresh() }
            case .background: store.appDidEnterBackground()
            default: break
            }
        }
    }
}
