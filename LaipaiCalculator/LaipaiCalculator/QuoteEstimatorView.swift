import SwiftUI
import UIKit

enum AreaUnit: String, CaseIterable, Identifiable {
    case sqm = "㎡"
    case sqft = "呎"

    var id: String { rawValue }
}

enum LengthUnit: String, CaseIterable, Identifiable {
    case mm = "mm"
    case cm = "cm"
    case m = "m"
    case inch = "in"

    var id: String { rawValue }

    var toMeters: Double {
        switch self {
        case .mm: return 0.001
        case .cm: return 0.01
        case .m: return 1
        case .inch: return 0.0254
        }
    }
}

enum CabinetSizeUnit: String, CaseIterable, Identifiable {
    case meter = "米"
    case feet = "英尺"

    var id: String { rawValue }

    var toMeters: Double {
        switch self {
        case .meter: return 1
        case .feet: return 0.3048
        }
    }
}

struct QuoteItem: Identifiable {
    let id = UUID()
    var name: String
    var width: Double
    var height: Double
    var unit: CabinetSizeUnit
    var unitPrice: Double

    var areaSqm: Double {
        width * unit.toMeters * height * unit.toMeters
    }

    var amount: Double { areaSqm * unitPrice }
}

struct QuoteEstimatorView: View {
    @State private var sqmText = "1"
    @State private var sqftText = "10.7639"
    @State private var lengthValue = "1000"
    @State private var lengthUnit: LengthUnit = .mm

    @State private var cabinetName = "衣柜"
    @State private var widthText = ""
    @State private var heightText = ""
    @State private var sizeUnit: CabinetSizeUnit = .meter
    @State private var unitPriceText = ""
    @State private var items: [QuoteItem] = []
    @State private var copiedMessage = ""
    @State private var isSyncingArea = false

    private let presets = ["玄关鞋柜", "电视柜", "衣柜", "地台床", "橱柜", "书柜", "阳台柜"]
    private let sqmToSqft = 10.7639

    var body: some View {
        NavigationView {
            ZStack {
                LaipaiTheme.charcoal.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        brandHeader
                        converterCard
                        estimatorCard
                        if !items.isEmpty {
                            resultCard
                        }
                    }
                    .padding(16)
                }
            }
            .navigationBarHidden(true)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private var brandHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("莱派家私订造")
                .font(.caption)
                .foregroundColor(LaipaiTheme.amberSoft)
            Text("定制算尺算价")
                .font(.title2.weight(.semibold))
                .foregroundColor(LaipaiTheme.cream)
            Text("面积换算、长度换算与柜体报价一次完成")
                .font(.footnote)
                .foregroundColor(LaipaiTheme.muted)
        }
    }

    private var converterCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("即时单位换算")
                .font(.headline)
                .foregroundColor(LaipaiTheme.cream)

            Text("平方米 ㎡  ↔  平方呎")
                .font(.subheadline)
                .foregroundColor(LaipaiTheme.amberSoft)

            HStack(spacing: 10) {
                labeledField("平方米 ㎡", text: $sqmText) { newValue in
                    guard !isSyncingArea, let value = Double(newValue) else { return }
                    isSyncingArea = true
                    sqftText = format(value * sqmToSqft)
                    isSyncingArea = false
                }
                labeledField("平方呎 sq ft", text: $sqftText) { newValue in
                    guard !isSyncingArea, let value = Double(newValue) else { return }
                    isSyncingArea = true
                    sqmText = format(value / sqmToSqft)
                    isSyncingArea = false
                }
            }

            Text("毫米 / 厘米 / 米 / 英寸")
                .font(.subheadline)
                .foregroundColor(LaipaiTheme.amberSoft)

            HStack {
                TextField("数值", text: $lengthValue)
                    .keyboardType(.decimalPad)
                    .padding(10)
                    .background(LaipaiTheme.keyFill)
                    .cornerRadius(10)
                    .foregroundColor(LaipaiTheme.cream)
                Picker("单位", selection: $lengthUnit) {
                    ForEach(LengthUnit.allCases) { unit in
                        Text(unit.rawValue).tag(unit)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
            }

            let meters = (Double(lengthValue) ?? 0) * lengthUnit.toMeters
            VStack(alignment: .leading, spacing: 6) {
                convertRow("毫米 mm", meters / LengthUnit.mm.toMeters)
                convertRow("厘米 cm", meters / LengthUnit.cm.toMeters)
                convertRow("米 m", meters / LengthUnit.m.toMeters)
                convertRow("英寸 in", meters / LengthUnit.inch.toMeters)
            }
        }
        .padding(16)
        .background(LaipaiTheme.charcoalElevated)
        .cornerRadius(18)
    }

    private var estimatorCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("柜体报价估算")
                .font(.headline)
                .foregroundColor(LaipaiTheme.cream)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(presets, id: \.self) { name in
                        Button(name) { cabinetName = name }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(cabinetName == name ? LaipaiTheme.amber : LaipaiTheme.keyFill)
                            .foregroundColor(cabinetName == name ? LaipaiTheme.charcoal : LaipaiTheme.cream)
                            .cornerRadius(12)
                    }
                }
            }

            TextField("柜体名称，如 玄关鞋柜", text: $cabinetName)
                .padding(10)
                .background(LaipaiTheme.keyFill)
                .cornerRadius(10)
                .foregroundColor(LaipaiTheme.cream)

            Picker("尺寸单位", selection: $sizeUnit) {
                ForEach(CabinetSizeUnit.allCases) { unit in
                    Text(unit.rawValue).tag(unit)
                }
            }
            .pickerStyle(SegmentedPickerStyle())

            HStack(spacing: 10) {
                TextField("宽度", text: $widthText)
                    .keyboardType(.decimalPad)
                    .padding(10)
                    .background(LaipaiTheme.keyFill)
                    .cornerRadius(10)
                    .foregroundColor(LaipaiTheme.cream)
                Text("×")
                    .foregroundColor(LaipaiTheme.amber)
                TextField("高度", text: $heightText)
                    .keyboardType(.decimalPad)
                    .padding(10)
                    .background(LaipaiTheme.keyFill)
                    .cornerRadius(10)
                    .foregroundColor(LaipaiTheme.cream)
            }

            TextField("单价（元 / ㎡）", text: $unitPriceText)
                .keyboardType(.decimalPad)
                .padding(10)
                .background(LaipaiTheme.keyFill)
                .cornerRadius(10)
                .foregroundColor(LaipaiTheme.cream)

            Button(action: addItem) {
                Text("加入房间清单")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(LaipaiTheme.amber)
                    .foregroundColor(LaipaiTheme.charcoal)
                    .cornerRadius(12)
            }
        }
        .padding(16)
        .background(LaipaiTheme.charcoalElevated)
        .cornerRadius(18)
    }

    private var resultCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("房间清单")
                    .font(.headline)
                    .foregroundColor(LaipaiTheme.cream)
                Spacer()
                Button("清空") { items.removeAll() }
                    .font(.caption)
                    .foregroundColor(LaipaiTheme.muted)
            }

            ForEach(items) { item in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(LaipaiTheme.cream)
                        Text("\(format(item.width)) × \(format(item.height)) \(item.unit.rawValue)  ·  \(format(item.areaSqm)) ㎡")
                            .font(.caption)
                            .foregroundColor(LaipaiTheme.muted)
                    }
                    Spacer()
                    Text("¥ \(format(item.amount))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(LaipaiTheme.amberSoft)
                }
                .padding(.vertical, 4)
            }

            Divider().background(LaipaiTheme.wood)

            HStack {
                Text("总面积")
                    .foregroundColor(LaipaiTheme.muted)
                Spacer()
                Text("\(format(totalArea)) ㎡  /  \(format(totalArea * sqmToSqft)) 呎")
                    .foregroundColor(LaipaiTheme.cream)
            }
            HStack {
                Text("合计金额")
                    .foregroundColor(LaipaiTheme.muted)
                Spacer()
                Text("¥ \(format(totalAmount))")
                    .font(.title3.weight(.bold))
                    .foregroundColor(LaipaiTheme.amber)
            }

            Button(action: copyQuote) {
                Text("一键复制报价文本")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(LaipaiTheme.wood)
                    .foregroundColor(LaipaiTheme.cream)
                    .cornerRadius(12)
            }

            if !copiedMessage.isEmpty {
                Text(copiedMessage)
                    .font(.caption)
                    .foregroundColor(LaipaiTheme.amberSoft)
            }
        }
        .padding(16)
        .background(LaipaiTheme.charcoalElevated)
        .cornerRadius(18)
    }

    private var totalArea: Double {
        items.reduce(0) { $0 + $1.areaSqm }
    }

    private var totalAmount: Double {
        items.reduce(0) { $0 + $1.amount }
    }

    private func labeledField(_ title: String, text: Binding<String>, onChange: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundColor(LaipaiTheme.muted)
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .padding(10)
                .background(LaipaiTheme.keyFill)
                .cornerRadius(10)
                .foregroundColor(LaipaiTheme.cream)
                .onChange(of: text.wrappedValue, perform: onChange)
        }
    }

    private func convertRow(_ title: String, _ value: Double) -> some View {
        HStack {
            Text(title)
                .foregroundColor(LaipaiTheme.muted)
            Spacer()
            Text(format(value))
                .foregroundColor(LaipaiTheme.cream)
        }
        .font(.subheadline)
    }

    private func addItem() {
        guard let width = Double(widthText), let height = Double(heightText), let price = Double(unitPriceText),
              width > 0, height > 0, price >= 0 else { return }
        let name = cabinetName.trimmingCharacters(in: .whitespacesAndNewlines)
        items.append(
            QuoteItem(
                name: name.isEmpty ? "定制柜体" : name,
                width: width,
                height: height,
                unit: sizeUnit,
                unitPrice: price
            )
        )
        widthText = ""
        heightText = ""
        copiedMessage = ""
    }

    private func copyQuote() {
        var lines = ["莱派家私订造 · 全屋定制报价", ""]
        for item in items {
            lines.append("\(item.name)：\(format(item.width)) × \(format(item.height)) \(item.unit.rawValue)，面积 \(format(item.areaSqm)) ㎡，单价 ¥\(format(item.unitPrice))/㎡，金额 ¥\(format(item.amount))")
        }
        lines.append("")
        lines.append("总面积：\(format(totalArea)) ㎡（\(format(totalArea * sqmToSqft)) 平方呎）")
        lines.append("合计金额：¥ \(format(totalAmount))")
        UIPasteboard.general.string = lines.joined(separator: "\n")
        copiedMessage = "报价文本已复制到剪贴板"
    }

    private func format(_ value: Double) -> String {
        if value.rounded() == value {
            return String(format: "%.0f", value)
        }
        return String(format: "%.4f", value).replacingOccurrences(of: "0+$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\.$", with: "", options: .regularExpression)
    }
}
