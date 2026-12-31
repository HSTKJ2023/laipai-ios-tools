import SwiftUI

struct CalculatorView: View {
    @StateObject private var engine = CalculatorEngine()
    @State private var showHistory = false

    private let rows: [[CalcKey]] = [
        [.clear, .sign, .percent, .op(.divide)],
        [.digit("7"), .digit("8"), .digit("9"), .op(.multiply)],
        [.digit("4"), .digit("5"), .digit("6"), .op(.subtract)],
        [.digit("1"), .digit("2"), .digit("3"), .op(.add)],
        [.backspace, .digit("0"), .decimal, .equals]
    ]

    var body: some View {
        ZStack {
            LaipaiTheme.charcoal.ignoresSafeArea()
            VStack(spacing: 12) {
                header
                displayPanel
                if showHistory {
                    historyPanel
                }
                keypad
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("莱派家私订造")
                    .font(.caption)
                    .foregroundColor(LaipaiTheme.amberSoft)
                Text("标准计算器")
                    .font(.title2.weight(.semibold))
                    .foregroundColor(LaipaiTheme.cream)
            }
            Spacer()
            Button(action: { showHistory.toggle() }) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.title3)
                    .foregroundColor(LaipaiTheme.amber)
                    .padding(10)
                    .background(LaipaiTheme.charcoalElevated)
                    .clipShape(Circle())
            }
        }
        .padding(.top, 8)
    }

    private var displayPanel: some View {
        VStack(alignment: .trailing, spacing: 8) {
            Text(engine.expression.isEmpty ? " " : engine.expression)
                .font(.title3)
                .foregroundColor(LaipaiTheme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(engine.display)
                .font(.system(size: 56, weight: .light, design: .rounded))
                .foregroundColor(LaipaiTheme.cream)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(18)
        .background(LaipaiTheme.charcoalElevated)
        .cornerRadius(20)
    }

    private var historyPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("最近计算")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(LaipaiTheme.amberSoft)
                Spacer()
                Button("清空") { engine.clearHistory() }
                    .font(.caption)
                    .foregroundColor(LaipaiTheme.muted)
            }
            if engine.history.isEmpty {
                Text("暂无记录")
                    .font(.caption)
                    .foregroundColor(LaipaiTheme.muted)
            } else {
                ScrollView {
                    VStack(alignment: .trailing, spacing: 8) {
                        ForEach(engine.history) { item in
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(item.expression)
                                    .font(.caption)
                                    .foregroundColor(LaipaiTheme.muted)
                                Text(item.result)
                                    .font(.headline)
                                    .foregroundColor(LaipaiTheme.cream)
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                }
                .frame(maxHeight: 120)
            }
        }
        .padding(12)
        .background(LaipaiTheme.charcoalElevated)
        .cornerRadius(16)
    }

    private var keypad: some View {
        GeometryReader { geo in
            let spacing: CGFloat = 10
            let keyHeight = max(52, (geo.size.height - spacing * 4) / 5)
            VStack(spacing: spacing) {
                ForEach(0..<rows.count, id: \.self) { rowIndex in
                    HStack(spacing: spacing) {
                        ForEach(rows[rowIndex], id: \.id) { key in
                            Button(action: { tap(key) }) {
                                Text(key.title)
                                    .font(.system(size: 26, weight: .medium, design: .rounded))
                                    .foregroundColor(key.foreground)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: keyHeight)
                                    .background(key.background)
                                    .cornerRadius(16)
                            }
                        }
                    }
                }
            }
        }
    }

    private func tap(_ key: CalcKey) {
        switch key {
        case .digit(let value): engine.inputDigit(value)
        case .decimal: engine.inputDecimal()
        case .clear: engine.allClear()
        case .sign: engine.toggleSign()
        case .percent: engine.percent()
        case .backspace: engine.backspace()
        case .equals: engine.evaluate()
        case .op(let op): engine.setOperator(op)
        }
    }
}

private enum CalcKey: Hashable {
    case digit(String)
    case decimal
    case clear
    case sign
    case percent
    case backspace
    case equals
    case op(CalculatorEngine.Operator)

    var id: String {
        switch self {
        case .digit(let value): return value
        case .decimal: return "."
        case .clear: return "AC"
        case .sign: return "±"
        case .percent: return "%"
        case .backspace: return "⌫"
        case .equals: return "="
        case .op(let op): return op.rawValue
        }
    }

    var title: String { id }

    var background: Color {
        switch self {
        case .op, .equals: return LaipaiTheme.amber
        case .clear, .sign, .percent, .backspace: return LaipaiTheme.wood
        default: return LaipaiTheme.keyFill
        }
    }

    var foreground: Color {
        switch self {
        case .op, .equals: return LaipaiTheme.charcoal
        default: return LaipaiTheme.cream
        }
    }
}
