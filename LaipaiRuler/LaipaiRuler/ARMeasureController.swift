import Foundation
import Combine
import ARKit
import SceneKit
import simd
import UIKit

final class ARMeasureController: NSObject, ObservableObject, ARSCNViewDelegate, ARSessionDelegate {
    @Published var statusText = "缓慢移动手机，对准测量起点"
    @Published var distanceMeters: Double?
    @Published var pointCount = 0
    @Published var sessionReady = false
    @Published var trackingLimited = false

    weak var sceneView: ARSCNView?

    private var startNode: SCNNode?
    private var endNode: SCNNode?
    private var lineNode: SCNNode?
    private var startPosition: SIMD3<Float>?
    private var endPosition: SIMD3<Float>?

    func attach(_ view: ARSCNView) {
        sceneView = view
        view.delegate = self
        view.session.delegate = self
        view.automaticallyUpdatesLighting = true
        view.autoenablesDefaultLighting = true
        view.scene = SCNScene()
        startSession()
    }

    func startSession() {
        guard ARWorldTrackingConfiguration.isSupported else {
            statusText = "当前设备不支持 AR 实景量尺"
            sessionReady = false
            return
        }
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal, .vertical]
        configuration.environmentTexturing = .automatic
        sceneView?.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        sessionReady = true
        statusText = "缓慢移动手机，对准测量起点"
    }

    func pauseSession() {
        sceneView?.session.pause()
    }

    func placePoint() {
        guard let view = sceneView else { return }
        let center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        guard let position = raycast(from: center, in: view) else {
            statusText = "未识别到平面，请对准墙面、地面或柜体后再定点"
            return
        }

        if startPosition == nil || (startPosition != nil && endPosition != nil) {
            clearVisuals()
            startPosition = position
            endPosition = nil
            startNode = makeSphere(at: position, color: UIColor(red: 0.83, green: 0.68, blue: 0.36, alpha: 1))
            if let startNode {
                view.scene.rootNode.addChildNode(startNode)
            }
            pointCount = 1
            distanceMeters = nil
            statusText = "已定点起点，请对准终点后再点「定点」"
            return
        }

        endPosition = position
        endNode = makeSphere(at: position, color: UIColor(red: 0.95, green: 0.90, blue: 0.78, alpha: 1))
        if let endNode {
            view.scene.rootNode.addChildNode(endNode)
        }
        if let start = startPosition {
            lineNode = makeLine(from: start, to: position)
            if let lineNode {
                view.scene.rootNode.addChildNode(lineNode)
            }
            let meters = Double(simd_distance(start, position))
            distanceMeters = meters
            pointCount = 2
            statusText = "测量完成，可保存该段尺寸"
        }
    }

    func undo() {
        if endPosition != nil {
            endNode?.removeFromParentNode()
            lineNode?.removeFromParentNode()
            endNode = nil
            lineNode = nil
            endPosition = nil
            distanceMeters = nil
            pointCount = startPosition == nil ? 0 : 1
            statusText = "已撤销终点，请重新对准终点"
            return
        }
        if startPosition != nil {
            clearAll()
            statusText = "已撤销起点"
        }
    }

    func clearAll() {
        clearVisuals()
        startPosition = nil
        endPosition = nil
        distanceMeters = nil
        pointCount = 0
        statusText = "已清空，请重新定点"
    }

    private func clearVisuals() {
        startNode?.removeFromParentNode()
        endNode?.removeFromParentNode()
        lineNode?.removeFromParentNode()
        startNode = nil
        endNode = nil
        lineNode = nil
    }

    private func raycast(from point: CGPoint, in view: ARSCNView) -> SIMD3<Float>? {
        if let query = view.raycastQuery(from: point, allowing: .estimatedPlane, alignment: .any) {
            if let hit = view.session.raycast(query).first {
                return simd_make_float3(hit.worldTransform.columns.3)
            }
        }
        if let query = view.raycastQuery(from: point, allowing: .existingPlaneGeometry, alignment: .any) {
            if let hit = view.session.raycast(query).first {
                return simd_make_float3(hit.worldTransform.columns.3)
            }
        }
        let hits = view.hitTest(point, types: [.featurePoint, .estimatedHorizontalPlane, .estimatedVerticalPlane, .existingPlaneUsingExtent])
        if let hit = hits.first {
            return simd_make_float3(hit.worldTransform.columns.3)
        }
        return nil
    }

    private func makeSphere(at position: SIMD3<Float>, color: UIColor) -> SCNNode {
        let sphere = SCNSphere(radius: 0.008)
        sphere.firstMaterial?.diffuse.contents = color
        sphere.firstMaterial?.lightingModel = .constant
        let node = SCNNode(geometry: sphere)
        node.simdPosition = position
        return node
    }

    private func makeLine(from start: SIMD3<Float>, to end: SIMD3<Float>) -> SCNNode {
        let distance = simd_distance(start, end)
        let cylinder = SCNCylinder(radius: 0.0022, height: CGFloat(distance))
        cylinder.firstMaterial?.diffuse.contents = UIColor(red: 0.83, green: 0.68, blue: 0.36, alpha: 1)
        cylinder.firstMaterial?.lightingModel = .constant
        let node = SCNNode(geometry: cylinder)
        node.simdPosition = (start + end) / 2
        node.look(at: SCNVector3(end.x, end.y, end.z), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 1, 0))
        return node
    }

    func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        DispatchQueue.main.async {
            switch camera.trackingState {
            case .normal:
                self.trackingLimited = false
            case .limited(let reason):
                self.trackingLimited = true
                switch reason {
                case .initializing:
                    self.statusText = "正在初始化 AR，请缓慢移动手机"
                case .excessiveMotion:
                    self.statusText = "移动过快，请放慢速度"
                case .insufficientFeatures:
                    self.statusText = "环境特征不足，请对准纹理更清晰的表面"
                case .relocalizing:
                    self.statusText = "正在重新定位，请保持稳定"
                @unknown default:
                    self.statusText = "追踪受限，请调整光线与角度"
                }
            case .notAvailable:
                self.trackingLimited = true
                self.statusText = "AR 追踪暂不可用"
            }
        }
    }
}
