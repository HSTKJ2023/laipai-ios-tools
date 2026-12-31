import Foundation
import Combine

struct HistoryItem: Identifiable, Equatable {
    let id = UUID()
    let expression: String
    let result: String
}

final class CalculatorEngine: ObservableObject {
    @Published var display: String = "0"
    @Published var expression: String = ""
    @Published var history: [HistoryItem] = []

    private var storedValue: Double?
    private var pendingOperator: Operator?
    private var isTyping = false
    private var justEvaluated = false
    private var lastOperand: Double?
    private var lastOperator: Operator?

    enum Operator: String {
        case add = "+"
        case subtract = "−"
        case multiply = "×"
        case divide = "÷"

        func apply(_ lhs: Double, _ rhs: Double) -> Double? {
            switch self {
            case .add: return lhs + rhs
            case .subtract: return lhs - rhs
            case .multiply: return lhs * rhs
            case .divide: return rhs == 0 ? nil : lhs / rhs
            }
        }
    }

    func inputDigit(_ digit: String) {
        if justEvaluated {
            display = digit
            expression = ""
            storedValue = nil
            pendingOperator = nil
            justEvaluated = false
            isTyping = true
            return
        }
        if !isTyping || display == "0" {
            display = digit
            isTyping = true
        } else if display.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: ".", with: "").count < 12 {
            display += digit
        }
    }

    func inputDecimal() {
        if justEvaluated {
            display = "0."
            expression = ""
            storedValue = nil
            pendingOperator = nil
            justEvaluated = false
            isTyping = true
            return
        }
        if !isTyping {
            display = "0."
            isTyping = true
            return
        }
        if !display.contains(".") {
            display += "."
        }
    }

    func toggleSign() {
        guard let value = Double(display) else { return }
        display = format(-value)
        isTyping = true
    }

    func percent() {
        guard let value = Double(display) else { return }
        let result: Double
        if let stored = storedValue, pendingOperator != nil {
            result = stored * value / 100.0
        } else {
            result = value / 100.0
        }
        display = format(result)
        isTyping = false
    }

    func backspace() {
        if justEvaluated { return }
        guard isTyping else { return }
        if display.count <= 1 || (display.count == 2 && display.hasPrefix("-")) {
            display = "0"
            isTyping = false
        } else {
            display.removeLast()
        }
    }

    func allClear() {
        display = "0"
        expression = ""
        storedValue = nil
        pendingOperator = nil
        isTyping = false
        justEvaluated = false
        lastOperand = nil
        lastOperator = nil
    }

    func setOperator(_ op: Operator) {
        guard let current = Double(display) else { return }
        if let stored = storedValue, let pending = pendingOperator, isTyping {
            if let result = pending.apply(stored, current) {
                storedValue = result
                display = format(result)
            } else {
                showError()
                return
            }
        } else {
            storedValue = current
        }
        pendingOperator = op
        expression = "\(format(storedValue ?? current)) \(op.rawValue)"
        isTyping = false
        justEvaluated = false
    }

    func evaluate() {
        guard let current = Double(display) else { return }

        let lhs: Double
        let op: Operator
        let rhs: Double

        if let pending = pendingOperator, let stored = storedValue {
            lhs = stored
            op = pending
            rhs = isTyping || !justEvaluated ? current : (lastOperand ?? current)
            lastOperand = rhs
            lastOperator = pending
        } else if justEvaluated, let lastOp = lastOperator, let lastRhs = lastOperand {
            lhs = current
            op = lastOp
            rhs = lastRhs
        } else {
            return
        }

        guard let result = op.apply(lhs, rhs) else {
            showError()
            return
        }

        let expr = "\(format(lhs)) \(op.rawValue) \(format(rhs))"
        let formatted = format(result)
        expression = "\(expr) ="
        display = formatted
        history.insert(HistoryItem(expression: expr, result: formatted), at: 0)
        if history.count > 20 {
            history = Array(history.prefix(20))
        }
        storedValue = result
        pendingOperator = nil
        isTyping = false
        justEvaluated = true
    }

    func clearHistory() {
        history.removeAll()
    }

    private func showError() {
        display = "错误"
        expression = "除数不能为 0"
        storedValue = nil
        pendingOperator = nil
        isTyping = false
        justEvaluated = true
    }

    private func format(_ value: Double) -> String {
        if value.isNaN || value.isInfinite {
            return "错误"
        }
        if abs(value) >= 1_000_000_000_000 {
            return String(format: "%.6g", value)
        }
        if value.rounded() == value && abs(value) < 1_000_000_000 {
            return String(format: "%.0f", value)
        }
        var text = String(format: "%.8f", value)
        while text.contains(".") && (text.hasSuffix("0") || text.hasSuffix(".")) {
            text.removeLast()
        }
        return text
    }
}
