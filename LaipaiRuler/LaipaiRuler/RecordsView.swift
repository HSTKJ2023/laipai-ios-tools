import SwiftUI
import UIKit

struct RecordsView: View {
    @EnvironmentObject private var store: MeasurementStore
    @State private var copiedMessage = ""

    private let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        return formatter
    }()

    var body: some View {
        NavigationView {
            ZStack {
                RulerTheme.slate.ignoresSafeArea()
                if store.records.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "tray")
                            .font(.largeTitle)
                            .foregroundColor(RulerTheme.gold)
                        Text("暂无量尺记录")
                            .font(.headline)
                            .foregroundColor(RulerTheme.cream)
                        Text("在实景量尺中保存尺寸后，会显示在这里。")
                            .font(.footnote)
                            .foregroundColor(RulerTheme.muted)
                    }
                } else {
                    List {
                        ForEach(store.records) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(item.tag)
                                        .font(.headline)
                                        .foregroundColor(RulerTheme.goldSoft)
                                    Spacer()
                                    Text(String(format: "%.1f cm", item.centimeters))
                                        .font(.headline)
                                        .foregroundColor(RulerTheme.cream)
                                }
                                Text(String(format: "%.0f mm  ·  %.3f m  ·  %.2f 英寸  ·  %.3f 英尺",
                                            item.millimeters, item.meters, item.inches, item.feet))
                                    .font(.caption)
                                    .foregroundColor(RulerTheme.muted)
                                Text(formatter.string(from: item.createdAt))
                                    .font(.caption2)
                                    .foregroundColor(RulerTheme.muted)
                            }
                            .padding(.vertical, 4)
                            .listRowBackground(RulerTheme.slateElevated)
                        }
                        .onDelete(perform: store.delete)
                    }
                    .listStyle(InsetGroupedListStyle())
                }
            }
            .navigationTitle("量尺记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("复制全部") {
                        UIPasteboard.general.string = store.clipboardText
                        copiedMessage = "全部尺寸已复制"
                    }
                    .disabled(store.records.isEmpty)
                    .foregroundColor(RulerTheme.gold)
                }
            }
            .overlay(alignment: .bottom) {
                if !copiedMessage.isEmpty {
                    Text(copiedMessage)
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RulerTheme.slateElevated)
                        .foregroundColor(RulerTheme.goldSoft)
                        .cornerRadius(10)
                        .padding(.bottom, 16)
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}
