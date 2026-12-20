import SwiftUI
import MapKit

/// Annotation tùy chỉnh trên bản đồ cho điểm đích, camera phạt nguội, sự cố giao thông và điểm rẽ.
final class SmartMapAnnotation: NSObject, MKAnnotation {
    enum Kind {
        case destination
        case speedCamera(SpeedCamera)
        case trafficIncident(TrafficIncident)
        case maneuver(RouteManeuver)
    }

    @objc dynamic var coordinate: CLLocationCoordinate2D
    var title: String?
    var subtitle: String?
    let kind: Kind

    init(coordinate: CLLocationCoordinate2D, title: String?, subtitle: String? = nil, kind: Kind) {
        self.coordinate = coordinate
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
        super.init()
    }
}

/// Polyline có phân biệt tuyến chính và tuyến thay thế.
final class RoutePolyline: MKPolyline {
    var isPrimary: Bool = true
    var routeID: UUID?
}

/// Vòng tròn cảnh báo bán kính 200m cho Camera phạt nguội.
final class CameraAlertCircle: MKCircle {}

/// Bản đồ GPS thực tế tích hợp MapKit + OpenStreetMap + 2D/3D + Xoay theo hướng di chuyển.
struct SmartMapView: UIViewRepresentable {
    @ObservedObject var mapService: MapService
    let userLocation: CLLocation?
    let userCourse: CLLocationDirection
    let navigationPhase: NavigationPhase
    let routes: [NavigationRoute]
    let selectedRouteID: UUID?
    let destination: PlaceResult?
    let speedCameras: [SpeedCamera]
    let trafficIncidents: [TrafficIncident]
    var onLongPressCoordinate: ((CLLocationCoordinate2D) -> Void)?
    var onSelectRoute: ((UUID) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.showsUserLocation = true
        mapView.showsCompass = true
        mapView.showsScale = true
        mapView.isPitchEnabled = true
        mapView.isRotateEnabled = true
        mapView.pointOfInterestFilter = .includingAll

        // Mặc định hiển thị Việt Nam (TP.HCM) cho tới khi có tín hiệu GPS thật
        let defaultRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 10.7769, longitude: 106.7009),
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
        )
        mapView.setRegion(defaultRegion, animated: false)

        // Nhấn giữ trên bản đồ để ghim điểm hoặc thêm Camera phạt nguội
        let longPress = UILongPressGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleLongPress(_:))
        )
        longPress.minimumPressDuration = 0.65
        mapView.addGestureRecognizer(longPress)

        // Phát hiện người dùng tự kéo bản đồ để tạm dừng auto-follow
        let pan = UIPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleUserPan(_:))
        )
        pan.delegate = context.coordinator
        mapView.addGestureRecognizer(pan)

        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.applyMapStyle(mapService.mapStyle, on: mapView)
        context.coordinator.syncRoutesAndOverlays(on: mapView)
        context.coordinator.syncAnnotations(on: mapView)
        context.coordinator.syncCameraIfNeeded(on: mapView)
    }

    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        var parent: SmartMapView
        private var currentStyle: MapLayerStyle?
        private var osmOverlay: OfflineAwareOSMTileOverlay?
        private var lastRecenterTrigger: UUID?
        private var lastZoomTrigger: UUID?
        private var hasCenteredInitialGPS = false
        private var lastRenderedRouteSignature: String = ""
        private var lastRenderedAnnotationSignature: String = ""

        init(_ parent: SmartMapView) {
            self.parent = parent
        }

        func applyMapStyle(_ style: MapLayerStyle, on mapView: MKMapView) {
            guard currentStyle != style else { return }
            currentStyle = style

            if let existing = osmOverlay {
                mapView.removeOverlay(existing)
                osmOverlay = nil
            }

            switch style {
            case .openStreetMap:
                mapView.mapType = .standard
                let overlay = OfflineAwareOSMTileOverlay(cacheDirectory: parent.mapService.offlineTileCacheURL)
                osmOverlay = overlay
                mapView.addOverlay(overlay, level: .aboveLabels)
            case .appleStandard:
                mapView.mapType = .standard
            case .appleSatellite:
                mapView.mapType = .satellite
            case .appleHybrid:
                mapView.mapType = .hybrid
            }
        }

        func syncRoutesAndOverlays(on mapView: MKMapView) {
            let routeSig = parent.routes.map { $0.id.uuidString }.joined(separator: ",")
                + "|sel:\(parent.selectedRouteID?.uuidString ?? "")"
                + "|cam:\(parent.speedCameras.count)-\(parent.speedCameras.map { $0.id.uuidString }.joined())"

            guard routeSig != lastRenderedRouteSignature else { return }
            lastRenderedRouteSignature = routeSig

            // Xóa polyline & circle cũ (giữ nguyên lớp OSM tile)
            let toRemove = mapView.overlays.filter { !($0 is OfflineAwareOSMTileOverlay) }
            mapView.removeOverlays(toRemove)

            // Vẽ tuyến thay thế trước, tuyến chính lên trên
            for route in parent.routes where route.id != parent.selectedRouteID {
                let coords = route.clCoordinates
                guard coords.count >= 2 else { continue }
                let poly = RoutePolyline(coordinates: coords, count: coords.count)
                poly.isPrimary = false
                poly.routeID = route.id
                mapView.addOverlay(poly, level: .aboveRoads)
            }

            if let primary = parent.routes.first(where: { $0.id == parent.selectedRouteID }) ?? parent.routes.first {
                let coords = primary.clCoordinates
                if coords.count >= 2 {
                    let poly = RoutePolyline(coordinates: coords, count: coords.count)
                    poly.isPrimary = true
                    poly.routeID = primary.id
                    mapView.addOverlay(poly, level: .aboveRoads)

                    // Khi đang xem trước tuyến, tự động thu phóng thấy toàn bộ lộ trình
                    if parent.navigationPhase == .previewing {
                        mapView.setVisibleMapRect(
                            poly.boundingMapRect,
                            edgePadding: UIEdgeInsets(top: 110, left: 48, bottom: 320, right: 48),
                            animated: true
                        )
                    }
                }
            }

            // Vẽ vòng tròn bán kính cảnh báo 200m cho từng Camera phạt nguội
            for cam in parent.speedCameras {
                let circle = CameraAlertCircle(center: cam.coordinate.coordinate, radius: cam.alertRadiusMeters)
                mapView.addOverlay(circle, level: .aboveRoads)
            }
        }

        func syncAnnotations(on mapView: MKMapView) {
            let sig = "\(parent.destination?.id.uuidString ?? "none")|"
                + "cam:\(parent.speedCameras.map { "\($0.id.uuidString)\($0.name)" }.joined())|"
                + "inc:\(parent.trafficIncidents.map { $0.id.uuidString }.joined())"
            guard sig != lastRenderedAnnotationSignature else { return }
            lastRenderedAnnotationSignature = sig

            let existing = mapView.annotations.filter { !($0 is MKUserLocation) }
            mapView.removeAnnotations(existing)

            if let dest = parent.destination {
                mapView.addAnnotation(
                    SmartMapAnnotation(
                        coordinate: dest.coordinate.coordinate,
                        title: dest.name,
                        subtitle: dest.address,
                        kind: .destination
                    )
                )
            }

            for cam in parent.speedCameras {
                let limitText = cam.speedLimitKmh.map { "Giới hạn \($0) km/h • Báo trước \(Int(cam.alertRadiusMeters))m" }
                    ?? "Cảnh báo trước \(Int(cam.alertRadiusMeters))m"
                mapView.addAnnotation(
                    SmartMapAnnotation(
                        coordinate: cam.coordinate.coordinate,
                        title: "📷 \(cam.name)",
                        subtitle: limitText,
                        kind: .speedCamera(cam)
                    )
                )
            }

            for incident in parent.trafficIncidents {
                mapView.addAnnotation(
                    SmartMapAnnotation(
                        coordinate: incident.coordinate.coordinate,
                        title: incident.title,
                        subtitle: incident.type.displayName,
                        kind: .trafficIncident(incident)
                    )
                )
            }
        }

        func syncCameraIfNeeded(on mapView: MKMapView) {
            // Xử lý nút phóng to / thu nhỏ
            if lastZoomTrigger != parent.mapService.zoomTrigger {
                lastZoomTrigger = parent.mapService.zoomTrigger
                let factor = parent.mapService.zoomDelta
                if factor > 0 {
                    var region = mapView.region
                    region.span.latitudeDelta = max(0.001, min(10.0, region.span.latitudeDelta * factor))
                    region.span.longitudeDelta = max(0.001, min(10.0, region.span.longitudeDelta * factor))
                    mapView.setRegion(region, animated: true)
                }
            }

            guard let location = parent.userLocation else { return }

            let forceRecenter = lastRecenterTrigger != parent.mapService.recenterTrigger
            if forceRecenter {
                lastRecenterTrigger = parent.mapService.recenterTrigger
            }

            if !hasCenteredInitialGPS {
                hasCenteredInitialGPS = true
                let cam = MKMapCamera(
                    lookingAtCenter: location.coordinate,
                    fromDistance: 1200,
                    pitch: parent.mapService.is3DMode ? 45 : 0,
                    heading: 0
                )
                mapView.setCamera(cam, animated: true)
                return
            }

            guard parent.mapService.isFollowingUser || forceRecenter else { return }
            guard parent.navigationPhase != .previewing else { return }

            let isNavigating = parent.navigationPhase == .navigating || parent.navigationPhase == .rerouting
            let distance: CLLocationDistance = isNavigating ? 420 : 1200
            let pitch: CGFloat = (parent.mapService.is3DMode && isNavigating) ? 58 : (parent.mapService.is3DMode ? 35 : 0)
            let heading: CLLocationDirection = isNavigating ? parent.userCourse : 0

            let camera = MKMapCamera(
                lookingAtCenter: location.coordinate,
                fromDistance: distance,
                pitch: pitch,
                heading: heading
            )
            mapView.setCamera(camera, animated: true)
        }

        // MARK: - Gestures

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began, let mapView = gesture.view as? MKMapView else { return }
            let point = gesture.location(in: mapView)
            let coordinate = mapView.convert(point, toCoordinateFrom: mapView)
            parent.onLongPressCoordinate?(coordinate)
        }

        @objc func handleUserPan(_ gesture: UIPanGestureRecognizer) {
            if gesture.state == .began {
                let service = parent.mapService
                Task { @MainActor in
                    service.isFollowingUser = false
                }
            }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }

        // MARK: - MKMapViewDelegate

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tileOverlay = overlay as? MKTileOverlay {
                return MKTileOverlayRenderer(tileOverlay: tileOverlay)
            }
            if let polyline = overlay as? RoutePolyline {
                let renderer = MKPolylineRenderer(polyline: polyline)
                if polyline.isPrimary {
                    renderer.strokeColor = UIColor(red: 0.09, green: 0.52, blue: 0.98, alpha: 0.95)
                    renderer.lineWidth = 8.5
                } else {
                    renderer.strokeColor = UIColor(red: 0.45, green: 0.53, blue: 0.64, alpha: 0.7)
                    renderer.lineWidth = 6.0
                }
                renderer.lineJoin = .round
                renderer.lineCap = .round
                return renderer
            }
            if let circle = overlay as? CameraAlertCircle {
                let renderer = MKCircleRenderer(circle: circle)
                renderer.fillColor = UIColor.systemRed.withAlphaComponent(0.14)
                renderer.strokeColor = UIColor.systemRed.withAlphaComponent(0.75)
                renderer.lineWidth = 2.0
                renderer.lineDashPattern = [6, 4]
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation { return nil }
            guard let smart = annotation as? SmartMapAnnotation else { return nil }

            let id = "SmartMarker"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
            view.annotation = annotation
            view.canShowCallout = true

            switch smart.kind {
            case .destination:
                view.markerTintColor = UIColor(red: 0.09, green: 0.52, blue: 0.98, alpha: 1.0)
                view.glyphImage = UIImage(systemName: "flag.checkered")
            case .speedCamera:
                view.markerTintColor = UIColor.systemRed
                view.glyphImage = UIImage(systemName: "camera.metering.center.weighted")
            case .trafficIncident(let incident):
                view.markerTintColor = UIColor.systemOrange
                view.glyphImage = UIImage(systemName: incident.type.systemImage)
            case .maneuver:
                view.markerTintColor = UIColor.systemBlue
                view.glyphImage = UIImage(systemName: "arrow.triangle.turn.up.right.diamond.fill")
            }
            return view
        }
    }
}
