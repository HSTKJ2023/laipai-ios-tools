import SwiftUI
import CoreMotion
import Combine

final class LevelMotion: ObservableObject {
    @Published var pitch: Double = 0
    @Published var roll: Double = 0
    @Published var available = true

    private let manager = CMMotionManager()

    var isLevel: Bool {
        abs(pitch) <= 0.5 && abs(roll) <= 0.5
    }

    func start() {
        guard manager.isDeviceMotionAvailable else {
            available = false
            return
        }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self = self, let motion = motion else { return }
            self.pitch = motion.attitude.pitch * 180 / .pi
            self.roll = motion.attitude.roll * 180 / .pi
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }
}

struct LevelView: View {
    @StateObject private var motion = LevelMotion()

    var body: some View {
        ZStack {
            RulerTheme.slate.ignoresSafeArea()
            VStack(spacing: 24) {
                VStack(spacing: 4) {
                    Text("莱派家私订造")
                        .font(.caption)
                        .foregroundColor(RulerTheme.goldSoft)
                    Text("水平仪")
                        .font(.title2.weight(.semibold))
                        .foregroundColor(RulerTheme.cream)
                    Text("倾角在 ±0.5° 内时气泡变为绿色")
                        .font(.footnote)
                        .foregroundColor(RulerTheme.muted)
                }

                if motion.available {
                    bubbleLevel
                    angleCards
                    Text(motion.isLevel ? "已水平" : "请调整至水平")
                        .font(.headline)
                        .foregroundColor(motion.isLevel ? RulerTheme.levelGreen : RulerTheme.gold)
                } else {
                    Text("当前设备无法读取运动传感器，水平仪不可用。")
                        .foregroundColor(RulerTheme.muted)
                        .multilineTextAlignment(.center)
                        .padding()
                }
                Spacer()
            }
            .padding(20)
        }
        .onAppear { motion.start() }
        .onDisappear { motion.stop() }
    }

    private var bubbleLevel: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let radius = size / 2 - 18
            let x = CGFloat(max(-1, min(1, motion.roll / 15))) * radius
            let y = CGFloat(max(-1, min(1, motion.pitch / 15))) * radius
            ZStack {
                Circle()
                    .fill(RulerTheme.slateElevated)
                Circle()
                    .stroke(motion.isLevel ? RulerTheme.levelGreen : RulerTheme.gold, lineWidth: 3)
                Circle()
                    .stroke(RulerTheme.muted.opacity(0.35), lineWidth: 1)
                    .frame(width: size * 0.45, height: size * 0.45)
                Rectangle()
                    .fill(RulerTheme.muted.opacity(0.35))
                    .frame(width: size * 0.72, height: 1)
                Rectangle()
                    .fill(RulerTheme.muted.opacity(0.35))
                    .frame(width: 1, height: size * 0.72)
                Circle()
                    .fill(motion.isLevel ? RulerTheme.levelGreen : RulerTheme.gold)
                    .frame(width: 36, height: 36)
                    .offset(x: x, y: y)
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
            }
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 280)
    }

    private var angleCards: some View {
        HStack(spacing: 12) {
            angleCard(title: "水平倾角", value: motion.roll)
            angleCard(title: "垂直倾角", value: motion.pitch)
        }
    }

    private func angleCard(title: String, value: Double) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundColor(RulerTheme.muted)
            Text(String(format: "%+.1f°", value))
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .foregroundColor(abs(value) <= 0.5 ? RulerTheme.levelGreen : RulerTheme.cream)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(RulerTheme.slateElevated)
        .cornerRadius(16)
    }
}
