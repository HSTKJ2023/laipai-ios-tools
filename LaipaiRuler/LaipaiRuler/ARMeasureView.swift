import SwiftUI
import ARKit
import SceneKit
import AVFoundation
import UIKit

struct ARSCNViewContainer: UIViewRepresentable {
    @ObservedObject var controller: ARMeasureController

    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero)
        controller.attach(view)
        return view
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}

    static func dismantleUIView(_ uiView: ARSCNView, coordinator: ()) {
        uiView.session.pause()
    }
}

struct ARMeasureScreen: View {
    @EnvironmentObject private var store: MeasurementStore
    @StateObject private var controller = ARMeasureController()
    @State private var cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var selectedTag = "墙宽"
    @State private var customTag = ""
    @State private var saveMessage = ""

    private let tags = ["墙宽", "柜高", "进深", "门洞", "窗宽", "层高"]

    var body: some View {
        ZStack {
            RulerTheme.slate.ignoresSafeArea()
            content
        }
        .onAppear(perform: requestCameraIfNeeded)
    }

    @ViewBuilder
    private var content: some View {
        if !ARWorldTrackingConfiguration.isSupported {
            permissionCard(
                title: "设备不支持实景量尺",
                message: "当前设备不支持 ARKit 世界追踪。请使用支持 AR 的 iPhone 或 iPad，或改用水平仪与量尺记录功能。"
            )
        } else if cameraStatus == .denied || cameraStatus == .restricted {
            permissionCard(
                title: "无法使用摄像头",
                message: "请在系统设置中允许「莱派量尺仪」访问相机，以便进行全屋定制实景测距量尺。"
            )
        } else if cameraStatus == .notDetermined {
            permissionCard(
                title: "需要相机权限",
                message: "实景量尺需要调用摄像头进行全屋定制测距。请允许相机权限后继续。"
            )
        } else {
            measureInterface
        }
    }

    private var measureInterface: some View {
        VStack(spacing: 0) {
            ZStack {
                ARSCNViewContainer(controller: controller)
                    .ignoresSafeArea(edges: .top)
                crosshair
                VStack {
                    liveReadout
                    Spacer()
                }
                .padding(.top, 12)
            }

            controlPanel
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            controller.startSession()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            controller.pauseSession()
        }
    }

    private var liveReadout: some View {
        VStack(spacing: 6) {
            Text("莱派量尺仪")
                .font(.caption)
                .foregroundColor(RulerTheme.goldSoft)
            if let meters = controller.distanceMeters {
                Text(String(format: "%.1f cm", meters * 100))
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                Text(distanceDetail(meters))
                    .font(.caption)
                    .foregroundColor(RulerTheme.goldSoft)
            } else {
                Text(controller.statusText)
                    .font(.subheadline)
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.55))
        .cornerRadius(14)
        .padding(.horizontal, 16)
    }

    private var crosshair: some View {
        ZStack {
            Circle()
                .stroke(RulerTheme.gold, lineWidth: 2)
                .frame(width: 28, height: 28)
            Rectangle()
                .fill(RulerTheme.gold)
                .frame(width: 18, height: 2)
            Rectangle()
                .fill(RulerTheme.gold)
                .frame(width: 2, height: 18)
        }
        .shadow(color: .black.opacity(0.4), radius: 2)
    }

    private var controlPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button(action: controller.placePoint) {
                    Text("定点")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RulerTheme.gold)
                        .foregroundColor(RulerTheme.slate)
                        .cornerRadius(12)
                }
                Button(action: controller.undo) {
                    Text("撤销")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RulerTheme.slateElevated)
                        .foregroundColor(RulerTheme.cream)
                        .cornerRadius(12)
                }
                Button(action: controller.clearAll) {
                    Text("清空")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RulerTheme.slateElevated)
                        .foregroundColor(RulerTheme.cream)
                        .cornerRadius(12)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(tags, id: \.self) { tag in
                        Button(tag) { selectedTag = tag }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(selectedTag == tag ? RulerTheme.gold : RulerTheme.slateElevated)
                            .foregroundColor(selectedTag == tag ? RulerTheme.slate : RulerTheme.cream)
                            .cornerRadius(12)
                    }
                }
            }

            Button(action: saveCurrent) {
                Text("保存该段尺寸")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(controller.distanceMeters == nil ? RulerTheme.slateElevated : RulerTheme.gold)
                    .foregroundColor(controller.distanceMeters == nil ? RulerTheme.muted : RulerTheme.slate)
                    .cornerRadius(12)
            }
            .disabled(controller.distanceMeters == nil)

            if !saveMessage.isEmpty {
                Text(saveMessage)
                    .font(.caption)
                    .foregroundColor(RulerTheme.goldSoft)
            }
        }
        .padding(14)
        .background(RulerTheme.slate)
    }

    private func permissionCard(title: String, message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill")
                .font(.system(size: 42))
                .foregroundColor(RulerTheme.gold)
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundColor(RulerTheme.cream)
            Text(message)
                .font(.body)
                .foregroundColor(RulerTheme.muted)
                .multilineTextAlignment(.center)
            if cameraStatus == .notDetermined {
                Button("允许使用相机") {
                    requestCameraIfNeeded()
                }
                .font(.headline)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(RulerTheme.gold)
                .foregroundColor(RulerTheme.slate)
                .cornerRadius(12)
            }
        }
        .padding(24)
    }

    private func requestCameraIfNeeded() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        cameraStatus = status
        if status == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    cameraStatus = granted ? .authorized : .denied
                }
            }
        }
    }

    private func saveCurrent() {
        guard let meters = controller.distanceMeters else { return }
        store.add(tag: selectedTag, meters: meters)
        saveMessage = "已保存：\(selectedTag) \(String(format: "%.1f cm", meters * 100))"
    }

    private func distanceDetail(_ meters: Double) -> String {
        String(
            format: "%.0f mm   %.3f m   %.2f 英寸   %.3f 英尺",
            meters * 1000,
            meters,
            meters / 0.0254,
            meters / 0.3048
        )
    }
}
