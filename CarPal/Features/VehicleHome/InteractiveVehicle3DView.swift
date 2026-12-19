import SceneKit
import simd
import SwiftUI
import UIKit
@preconcurrency import GLTFKit2

/// SceneKit's scene graph isn't declared Sendable, but the GLB is fully parsed
/// before this value crosses back to the main actor. All later scene mutations
/// and rendering remain on the main actor.
nonisolated private struct LoadedGLTFAsset: @unchecked Sendable {
    let asset: GLTFAsset
}

struct InteractiveVehicle3DView: UIViewRepresentable {
    let hoodOpen: Bool
    @Binding var isLoading: Bool
    @Binding var loadError: String?
    @Binding var resetToken: Int
    @Binding var selectedRegion: NX300VehicleRegion?
    var warningRegions: Set<NX300VehicleRegion> = []
    var urgentRegions: Set<NX300VehicleRegion> = []
    var interactive = false
    var lowTire: TirePosition? = nil
    var onTire: (TirePosition) -> Void = { _ in }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            isLoading: $isLoading,
            loadError: $loadError,
            resetToken: $resetToken,
            selectedRegion: $selectedRegion
        )
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.scene = SCNScene()
        view.autoenablesDefaultLighting = true
        // Use our own orbit/zoom gestures so SceneKit's camera controller
        // doesn't compete with single taps on the part markers.
        view.allowsCameraControl = false
        view.antialiasingMode = .multisampling4X
        view.accessibilityLabel = "2020 Lexus NX 300. Drag to rotate and pinch to zoom."
        context.coordinator.attach(to: view)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.selectedRegion = $selectedRegion
        context.coordinator.interactive = interactive
        context.coordinator.onTire = onTire
        context.coordinator.updateWarnings(warningRegions.union(urgentRegions), lowTire: lowTire)
        context.coordinator.resetViewIfNeeded(resetToken)
        context.coordinator.showBay(hoodOpen)
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private var isLoading: Binding<Bool>
        private var loadError: Binding<String?>
        private var lastResetToken: Int
        var selectedRegion: Binding<NX300VehicleRegion?>
        private weak var sceneView: SCNView?
        private weak var pitchPivot: SCNNode?
        private var pitch: Float = 0
        private weak var vehiclePivot: SCNNode?
        private var showingBay = false
        var interactive = false {
            didSet {
                guard oldValue != interactive else { return }
                for marker in markers.values { marker.isHidden = !interactive || showingBay }
            }
        }
        var onTire: (TirePosition) -> Void = { _ in }
        private enum Target: Hashable {
            case system(NX300VehicleRegion)
            case wheel(TirePosition)
        }
        private var warnings: Set<Target> = []
        private var markers: [Target: SCNNode] = [:]
        private var halos: [Target: SCNNode] = [:]
        private weak var vehicleRoot: SCNNode?

        func updateWarnings(_ regions: Set<NX300VehicleRegion>, lowTire: TirePosition?) {
            var next = Set(regions.map(Target.system))
            if let lowTire { next.insert(.wheel(lowTire)) }
            for target in warnings.symmetricDifference(next) {
                updateTint(target, warning: next.contains(target))
            }
            warnings = next
        }

        func showBay(_ open: Bool) {
            guard open != showingBay,
                  let vehiclePivot, let cameraNode,
                  let hood = vehiclePivot.childNode(withName: "Hood", recursively: true) else { return }
            showingBay = open
            for marker in markers.values { marker.isHidden = open || !interactive }
            SCNTransaction.begin()
            SCNTransaction.animationDuration = UIAccessibility.isReduceMotionEnabled ? 0 : 0.55
            // Blender +Y maps to glTF -Z. The exported node origin is the cowl hinge.
            resetPitch()
            hood.eulerAngles.z = open ? -1.04 : 0
            vehiclePivot.eulerAngles = SCNVector3(0, open ? 0 : -0.28, 0)
            vehiclePivot.position = open ? SCNVector3(1.46, -0.32, 0) : SCNVector3Zero
            cameraNode.position = open ? SCNVector3(-3.48, 2.54, 0) : initialCameraPosition
            SCNTransaction.commit()
        }
        private weak var cameraNode: SCNNode?
        private let initialCameraPosition = SCNVector3(-5.14, 1.65, 3.15)

        init(
            isLoading: Binding<Bool>,
            loadError: Binding<String?>,
            resetToken: Binding<Int>,
            selectedRegion: Binding<NX300VehicleRegion?>
        ) {
            self.isLoading = isLoading
            self.loadError = loadError
            self.lastResetToken = resetToken.wrappedValue
            self.selectedRegion = selectedRegion
        }

        func resetViewIfNeeded(_ token: Int) {
            guard token != lastResetToken else { return }
            lastResetToken = token
            guard let vehiclePivot, let cameraNode else { return }
            resetPitch()
            vehiclePivot.eulerAngles = SCNVector3(0, -0.28, 0)
            cameraNode.position = initialCameraPosition
        }

        func attach(to view: SCNView) {
            sceneView = view
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            pan.delegate = self
            pan.maximumNumberOfTouches = 1
            pan.cancelsTouchesInView = false
            view.addGestureRecognizer(pan)
            let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
            pinch.cancelsTouchesInView = false
            view.addGestureRecognizer(pinch)
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleHotspotTap(_:)))
            tap.cancelsTouchesInView = false
            view.addGestureRecognizer(tap)
            guard let url = Bundle.main.url(forResource: "nx300-astra", withExtension: "glb") else {
                isLoading.wrappedValue = false
                loadError.wrappedValue = "The bundled 3D model could not be found."
                return
            }

            // GLTFKit2's completion handler runs on its private asset-loader
            // queue. A closure created from this @MainActor coordinator can
            // inherit main-actor isolation and trap when GLTFKit2 invokes it on
            // that worker queue. Use its synchronous URL loader inside a
            // detached task instead, then return the fully parsed scene to the
            // main actor before touching the view or scene graph.
            let loadTask = Task.detached(priority: .userInitiated) { () throws -> LoadedGLTFAsset in
                let asset = try GLTFAsset(url: url)
                guard asset.defaultScene != nil else {
                    throw NSError(
                        domain: "CarPal.VehicleModel",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "The 3D model did not contain a default scene."]
                    )
                }
                return LoadedGLTFAsset(asset: asset)
            }

            Task { @MainActor [weak self] in
                do {
                    let loaded = try await loadTask.value
                    guard let self, let sceneView = self.sceneView else { return }
                    let scene = SCNScene(gltfAsset: loaded.asset)
                    guard self.prepare(scene: scene) else {
                        self.isLoading.wrappedValue = false
                        return
                    }
                    sceneView.scene = scene
                    // Projection and rendering must use the same camera. SceneKit
                    // otherwise chooses a point of view automatically.
                    sceneView.pointOfView = self.cameraNode
                    self.isLoading.wrappedValue = false
                    self.loadError.wrappedValue = nil
                } catch {
                    self?.isLoading.wrappedValue = false
                    self?.loadError.wrappedValue = error.localizedDescription
                }
            }
        }

        // Give drags starting inside the viewer priority over page scrolling.
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            guard let scroll = otherGestureRecognizer.view as? UIScrollView,
                  sceneView?.isDescendant(of: scroll) == true else { return false }
            return otherGestureRecognizer === scroll.panGestureRecognizer
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            vehiclePivot != nil && !showingBay
        }

        private func resetPitch() {
            pitch = 0
            pitchPivot?.simdOrientation = simd_quatf(angle: 0, axis: SIMD3(1, 0, 0))
        }

        @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard let vehiclePivot, let pitchPivot, !showingBay,
                  recognizer.state == .began || recognizer.state == .changed else { return }
            let translation = recognizer.translation(in: recognizer.view)
            recognizer.setTranslation(.zero, in: recognizer.view)

            // Pitch around screen-right, independent of the car's heading.
            // Keeping yaw on the inner pivot avoids roll during diagonal drags.
            let right = simd_normalize(SIMD3<Float>(initialCameraPosition.z, 0, -initialCameraPosition.x))
            let radiansPerPoint: Float = 0.008
            pitch = (pitch + Float(translation.y) * radiansPerPoint)
                .truncatingRemainder(dividingBy: 2 * .pi)
            pitchPivot.simdOrientation = simd_quatf(angle: pitch, axis: right)
            vehiclePivot.eulerAngles.y += Float(translation.x) * radiansPerPoint
        }

        @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
            guard let cameraNode else { return }
            let current = cameraNode.position
            let length = sqrt(current.x * current.x + current.y * current.y + current.z * current.z)
            guard length > 0 else { return }
            let distance = max(3.5, min(10.5, length / Float(recognizer.scale)))
            let factor = distance / length
            cameraNode.position = SCNVector3(current.x * factor, current.y * factor, current.z * factor)
            recognizer.scale = 1
        }

        @objc private func handleHotspotTap(_ recognizer: UITapGestureRecognizer) {
            guard interactive, !showingBay, recognizer.state == .ended,
                  let view = recognizer.view as? SCNView, let vehicleRoot else { return }
            let point = recognizer.location(in: view)
            let hit = view.hitTest(point, options: nil).first
            var node = hit?.node
            while let current = node {
                if let target = markers.first(where: { $0.value === current })?.key {
                    select(target)
                    return
                }
                if let name = current.name, let tire = TirePosition(rawValue: name) {
                    onTire(tire)
                    return
                }
                node = current.parent
            }

            // Battery and exhaust share larger meshes. Restrict selection to the
            // corresponding patches of the visible surface in vehicle coordinates.
            guard let hit else { return }
            let p = vehicleRoot.presentation.convertPosition(hit.worldCoordinates, from: nil)
            if p.x > 1.8 && p.y < 0.62 && p.y > 0.12 {
                selectedRegion.wrappedValue = .emissions
            } else if (-1.75 ... -0.95).contains(p.x), p.z > 0.36, p.z < 0.66, p.y > 0.73, p.y < 1.15 {
                selectedRegion.wrappedValue = .electrical
            } else if (-2.22 ... -1.0).contains(p.x), abs(p.z) < 0.68, p.y > 0.7, p.y < 1.15 {
                selectedRegion.wrappedValue = .engine
            }
        }

        private func select(_ target: Target) {
            switch target {
            case .wheel(let tire): onTire(tire)
            case .system(let region): selectedRegion.wrappedValue = region
            }
        }

        private func prepare(scene: SCNScene) -> Bool {
            // Group the authored parts so rotation and markers share one transform.
            let importedRoots = scene.rootNode.childNodes
            guard !importedRoots.isEmpty else {
                loadError.wrappedValue = "The NX 300 model has no vehicle geometry."
                return false
            }
            let vehicle = SCNNode()
            vehicle.name = "NX300_VehicleRoot"
            for node in importedRoots {
                node.removeFromParentNode()
                vehicle.addChildNode(node)
            }
            scene.rootNode.addChildNode(vehicle)

            let bounds = vehicle.boundingBox
            let minimum = bounds.min
            let maximum = bounds.max
            let center = SCNVector3((minimum.x + maximum.x) / 2, (minimum.y + maximum.y) / 2, (minimum.z + maximum.z) / 2)
            vehicle.position = SCNVector3(-center.x, -center.y, -center.z)

            let pivot = SCNNode()
            pivot.name = "carpal.vehicle-pivot"
            pivot.addChildNode(vehicle)
            pivot.eulerAngles.y = -0.28
            let tilt = SCNNode()
            tilt.name = "carpal.pitch-pivot"
            tilt.addChildNode(pivot)
            scene.rootNode.addChildNode(tilt)
            pitchPivot = tilt
            vehiclePivot = pivot
            vehicleRoot = vehicle

            // Keep pins in the imported model's coordinate system. The GLB
            // submeshes contain authored vertex offsets, so parenting pins to
            // individual mesh nodes applies those offsets twice. Root-level
            // anchors follow the full vehicle rotation while staying at the
            // hood, exhaust, and wheel locations.
            let markerFreeCapture: Bool
            #if DEBUG
            markerFreeCapture = ProcessInfo.processInfo.arguments.contains("-m11CleanCapture")
            #else
            markerFreeCapture = false
            #endif
            if !markerFreeCapture {
                addHotspot(.system(.engine), at: SCNVector3(-1.80, 1.07, 0), on: vehicle)
                addHotspot(.system(.electrical), at: SCNVector3(-1.10, 1.15, 0.45), on: vehicle)
                addHotspot(.system(.emissions), at: SCNVector3(2.04, 0.42, 0.91), on: vehicle)
                for tire in TirePosition.allCases {
                    guard let wheel = vehicle.childNode(withName: tire.rawValue, recursively: true) else { continue }
                    let bounds = wheel.boundingBox
                    let center = wheel.convertPosition(SCNVector3(
                        (bounds.min.x + bounds.max.x) / 2,
                        (bounds.min.y + bounds.max.y) / 2,
                        bounds.max.z > 0 ? bounds.max.z + 0.025 : bounds.min.z - 0.025
                    ), to: vehicle)
                    addHotspot(.wheel(tire), at: center, on: vehicle)
                }
            }

            let camera = SCNCamera()
            camera.fieldOfView = 38
            camera.zNear = 0.1
            camera.zFar = 100
            let cameraNode = SCNNode()
            cameraNode.name = "carpal.camera"
            cameraNode.camera = camera
            cameraNode.position = initialCameraPosition
            // Keep the camera aimed at the origin as the bay moves into focus.
            let focus = SCNNode()
            scene.rootNode.addChildNode(focus)
            let lookAt = SCNLookAtConstraint(target: focus)
            lookAt.isGimbalLockEnabled = true
            cameraNode.constraints = [lookAt]
            scene.rootNode.addChildNode(cameraNode)
            self.cameraNode = cameraNode

            scene.lightingEnvironment.intensity = 1.2
            scene.background.contents = UIColor.clear
            return true
        }

        private func addHotspot(
            _ target: Target, at position: SCNVector3, on vehicle: SCNNode
        ) {
            let marker = SCNNode()
            marker.isHidden = !interactive || showingBay
            marker.position = position
            vehicle.addChildNode(marker)
            markers[target] = marker

            let aura = SCNNode()
            marker.addChildNode(aura)
            halos[target] = aura
            switch target {
            case .wheel(let wheel):
                outline(wheel.rawValue, in: vehicle, on: aura)
            case .system(.engine):
                // Outer boundary sampled from the Astra hood panel, lifted 9 mm.
                let edge = [
                    SCNVector3(-2.161, 0.885, 0.0),
                    SCNVector3(-2.16, 0.885, 0.148),
                    SCNVector3(-2.154, 0.885, 0.295),
                    SCNVector3(-2.134, 0.885, 0.443),
                    SCNVector3(-2.079, 0.891, 0.588),
                    SCNVector3(-1.905, 0.92, 0.671),
                    SCNVector3(-1.717, 0.96, 0.694),
                    SCNVector3(-1.587, 0.998, 0.705),
                    SCNVector3(-1.475, 1.017, 0.712),
                    SCNVector3(-1.336, 1.033, 0.715),
                    SCNVector3(-1.185, 1.047, 0.713),
                    SCNVector3(-1.043, 1.056, 0.709),
                    SCNVector3(-1.071, 1.066, 0.551),
                    SCNVector3(-1.091, 1.073, 0.394),
                    SCNVector3(-1.104, 1.078, 0.236),
                    SCNVector3(-1.111, 1.08, 0.079)
                ]
                let opposite = edge.dropFirst().reversed().map { SCNVector3($0.x, $0.y, -$0.z) }
                trace(edge + opposite, in: vehicle, on: aura)
            case .system(.electrical):
                // Project the battery footprint onto the hood above the shared bay mesh.
                trace([SCNVector3(-1.66, 1.005, 0.38), SCNVector3(-1.35, 1.059, 0.38),
                       SCNVector3(-1.35, 1.059, 0.62), SCNVector3(-1.66, 1.005, 0.62)],
                      in: vehicle, on: aura)
            case .system(.emissions):
                // The exhaust surrounds are part of the body mesh. Trace their trapezoidal lips.
                for side: Float in [-1, 1] {
                    let lip = [SCNVector3(2.29, 0.26, side * 0.4),
                               SCNVector3(2.28, 0.21, side * 0.46),
                               SCNVector3(2.22, 0.21, side * 0.69),
                               SCNVector3(2.19, 0.26, side * 0.74),
                               SCNVector3(2.22, 0.29, side * 0.69),
                               SCNVector3(2.28, 0.29, side * 0.44)]
                    trace(lip, in: vehicle, on: aura)
                }
            case .system(.tires): break
            }
            updateTint(target, warning: warnings.contains(target))
        }

        private func updateTint(_ target: Target, warning: Bool) {
            let tint = warning ? UIColor(red: 1, green: 0.91, blue: 0.47, alpha: 1) : .white
            halos[target]?.enumerateChildNodes { node, _ in
                node.geometry?.firstMaterial?.diffuse.contents = tint
            }
        }

        private func trace(_ points: [SCNVector3], in vehicle: SCNNode, on aura: SCNNode) {
            for i in points.indices {
                let start = vehicle.convertPosition(points[i], to: aura)
                let end = vehicle.convertPosition(points[(i+1) % points.count], to: aura)
                let delta = SIMD3<Float>(end) - SIMD3<Float>(start)
                for radius in [0.009, 0.021] {
                    let node = part(SCNCylinder(radius: radius, height: CGFloat(simd_length(delta))), color: .white, on: aura)
                    node.simdPosition = SIMD3<Float>(start) + delta / 2
                    node.simdOrientation = simd_quatf(from: SIMD3(0,1,0), to: simd_normalize(delta))
                    node.opacity = radius < 0.01 ? 1 : 0.18
                }
            }
        }

        // Render expanded back faces of the actual mesh. The original depth buffer
        // masks the interior, leaving a soft silhouette at any viewing angle.
        private func outline(_ name: String, in vehicle: SCNNode, on aura: SCNNode) {
            guard let root = vehicle.childNode(withName: name, recursively: true) else { return }
            let bounds = root.boundingBox
            let center = (SIMD3<Float>(bounds.min) + SIMD3<Float>(bounds.max)) / 2
            var meshes = [root]
            root.enumerateChildNodes { node, _ in meshes.append(node) }
            for mesh in meshes {
                guard let geometry = mesh.geometry else { continue }
                for (scale, alpha) in [(Float(1.025), 0.85), (1.06, 0.28), (1.105, 0.12)] {
                    guard let copy = geometry.copy() as? SCNGeometry else { continue }
                    let shell = part(copy, color: .white, on: aura)
                    let material = copy.firstMaterial!
                    material.cullMode = .front
                    material.writesToDepthBuffer = false
                    shell.opacity = CGFloat(alpha)
                    shell.renderingOrder = 5
                    var expand = matrix_identity_float4x4
                    expand.columns.0.x = scale
                    expand.columns.1.y = scale
                    expand.columns.2.z = scale
                    expand.columns.3 = SIMD4(center * (1 - scale), 1)
                    shell.simdTransform = root.simdConvertTransform(expand, to: aura)
                        * mesh.simdConvertTransform(matrix_identity_float4x4, to: root)
                }
            }
        }

        @discardableResult
        private func part(_ geometry: SCNGeometry, color: UIColor, on parent: SCNNode) -> SCNNode {
            let material = SCNMaterial()
            material.lightingModel = .constant
            material.diffuse.contents = color
            geometry.materials = [material]
            let node = SCNNode(geometry: geometry)
            node.categoryBitMask = 2
            parent.addChildNode(node)
            return node
        }
    }
}
