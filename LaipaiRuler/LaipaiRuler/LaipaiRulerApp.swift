import SwiftUI

@main
struct LaipaiRulerApp: App {
    @StateObject private var store = MeasurementStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
