import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            CalculatorView()
                .tabItem {
                    Image(systemName: "plus.slash.minus")
                    Text("标准计算器")
                }

            QuoteEstimatorView()
                .tabItem {
                    Image(systemName: "ruler")
                    Text("定制算尺算价")
                }
        }
        .accentColor(LaipaiTheme.amber)
    }
}
