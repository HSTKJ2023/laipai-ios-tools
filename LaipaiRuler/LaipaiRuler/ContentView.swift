import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            ARMeasureScreen()
                .tabItem {
                    Image(systemName: "camera.viewfinder")
                    Text("实景量尺")
                }

            LevelView()
                .tabItem {
                    Image(systemName: "circle.circle")
                    Text("水平仪")
                }

            RecordsView()
                .tabItem {
                    Image(systemName: "list.bullet.rectangle")
                    Text("量尺记录")
                }
        }
        .accentColor(RulerTheme.gold)
    }
}
