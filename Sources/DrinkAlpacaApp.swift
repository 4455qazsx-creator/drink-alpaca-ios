import SwiftUI

@main
struct DrinkAlpacaApp: App {
    @StateObject private var model = AppModel.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .onAppear {
                    model.onAppear()
                }
        }
        .onChange(of: scenePhase) { phase in
            model.handleScenePhase(phase)
        }
    }
}
