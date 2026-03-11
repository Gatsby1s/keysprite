import SwiftUI

@main
struct KeySpriteMacApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup(Brand.productName) {
            ContentView()
                .environmentObject(model)
                .onAppear {
                    model.handleInitialAppearance()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    guard newPhase == .active else {
                        return
                    }

                    model.handleAppDidBecomeActive()
                }
        }
        .defaultSize(width: 1320, height: 860)

        MenuBarExtra(Brand.shortName, systemImage: "cursorarrow.click.2") {
            MenuBarView()
                .environmentObject(model)
        }
    }
}
