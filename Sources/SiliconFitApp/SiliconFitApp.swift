import SwiftUI

@main
struct SiliconFitApp: App {
    private let state = AppState()

    var body: some Scene {
        Window("SiliconFit", id: "main") {
            MainWindowView(state: state)
                .frame(minWidth: 960, minHeight: 640)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1120, height: 720)

        MenuBarExtra("SiliconFit Guard", systemImage: "cpu.fill") {
            MenuBarGuardView(state: state)
        }
        .menuBarExtraStyle(.window)
    }
}
