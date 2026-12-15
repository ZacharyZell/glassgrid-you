import AppKit
import CoreLocation
import Foundation
import Observation
import YouTubeMacCore

/// Pure `Sendable` coordinate snapshot extracted from a genuine OS `CLLocation` fix so callers outside
/// `StreamingGeolocationBridge` never need to import `CoreLocation`.
public struct StreamingGeolocationFix: Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public let accuracy: Double
    public let altitude: Double?
    public let altitudeAccuracy: Double?
    public let heading: Double?
    public let speed: Double?
    public let timestampMs: Double

    public init(location: CLLocation) {
        self.latitude = location.coordinate.latitude
        self.longitude = location.coordinate.longitude
        self.accuracy = location.horizontalAccuracy.isFinite && location.horizontalAccuracy >= 0
            ? location.horizontalAccuracy
            : 0
        self.altitude = (location.verticalAccuracy >= 0 && location.altitude.isFinite) ? location.altitude : nil
        self.altitudeAccuracy = (location.verticalAccuracy >= 0 && location.verticalAccuracy.isFinite) ? location.verticalAccuracy : nil
        self.heading = (location.course >= 0 && location.course.isFinite) ? location.course : nil
        self.speed = (location.speed >= 0 && location.speed.isFinite) ? location.speed : nil
        self.timestampMs = location.timestamp.timeIntervalSince1970 * 1000.0
    }
}

/// Typed W3C-compatible error returned by `StreamingGeolocationBridge` when real macOS Location Services
/// cannot produce a genuine coordinate fix. Never synthesizes or spoofs coordinates.
public enum StreamingLocationError: Error, Equatable, Sendable {
    case permissionDenied(String = "Location permission denied.")
    case positionUnavailable(String = "Unable to determine current location from macOS Location Services.")
    case timeout(String = "macOS Location Services request timed out.")

    public var w3cCode: Int {
        switch self {
        case .permissionDenied:
            return 1
        case .positionUnavailable:
            return 2
        case .timeout:
            return 3
        }
    }

    public var message: String {
        switch self {
        case .permissionDenied(let msg),
             .positionUnavailable(let msg),
             .timeout(let msg):
            return msg
        }
    }
}

/// Real macOS `CoreLocation` bridge for allowlisted live TV and regional sports streaming origins
/// (such as `tv.youtube.com`). Strictly returns genuine OS `CLLocation` fixes or typed W3C errors.
@MainActor
@Observable
public final class StreamingGeolocationBridge: NSObject, CLLocationManagerDelegate {
    public private(set) var authorizationStatus: StreamingLocationAuthStatus

    private static let requestTimeoutSeconds: TimeInterval = 12.0

    private struct PendingLocationRequest {
        let id: UUID
        var awaitingAuthorization: Bool
        let continuation: CheckedContinuation<Result<CLLocation, StreamingLocationError>, Never>
    }

    @ObservationIgnored
    nonisolated(unsafe) private let manager: CLLocationManager

    @ObservationIgnored
    nonisolated(unsafe) private var pendingRequest: PendingLocationRequest?

    @ObservationIgnored
    nonisolated(unsafe) private var timeoutTask: Task<Void, Never>?

    public override init() {
        let manager = CLLocationManager()
        self.manager = manager
        self.authorizationStatus = Self.mapStatus(manager.authorizationStatus)
        super.init()
        manager.delegate = self
    }

    deinit {
        timeoutTask?.cancel()
        timeoutTask = nil
        manager.delegate = nil
        manager.stopUpdatingLocation()
        if let pending = pendingRequest {
            pendingRequest = nil
            pending.continuation.resume(returning: .failure(.positionUnavailable("Location service torn down.")))
        }
    }

    public func refreshStatus() {
        let mapped = Self.mapStatus(manager.authorizationStatus)
        if authorizationStatus != mapped {
            authorizationStatus = mapped
        }
    }

    public func requestAuthorizationIfNeeded() {
        refreshStatus()
        guard authorizationStatus == .notDetermined else { return }
        manager.requestWhenInUseAuthorization()
    }

    public func openSystemLocationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    /// Requests a single genuine OS location fix from `CLLocationManager`, timing out after 12 seconds
    /// and superseding any earlier in-flight request. Never returns fake or fallback coordinates.
    public func requestRealOSLocation(enableHighAccuracy: Bool) async -> Result<CLLocation, StreamingLocationError> {
        refreshStatus()

        guard CLLocationManager.locationServicesEnabled() else {
            return .failure(.positionUnavailable("macOS Location Services are turned off in System Settings."))
        }

        if authorizationStatus == .denied || authorizationStatus == .restricted {
            return .failure(.permissionDenied("Location access is denied or restricted for GlassGrid You."))
        }

        // Supersede any existing in-flight request cleanly before creating the next continuation.
        finishPendingRequest(
            with: .failure(.positionUnavailable("Geolocation request superseded by a newer request."))
        )

        manager.desiredAccuracy = enableHighAccuracy
            ? kCLLocationAccuracyBest
            : kCLLocationAccuracyHundredMeters

        let requestID = UUID()
        let needsAuth = (authorizationStatus == .notDetermined)

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                self.pendingRequest = PendingLocationRequest(
                    id: requestID,
                    awaitingAuthorization: needsAuth,
                    continuation: continuation
                )

                self.timeoutTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .seconds(Self.requestTimeoutSeconds))
                    guard !Task.isCancelled,
                          let self,
                          self.pendingRequest?.id == requestID else {
                        return
                    }
                    self.manager.stopUpdatingLocation()
                    self.finishPendingRequest(
                        with: .failure(.timeout("macOS Location Services timed out waiting for a location fix."))
                    )
                }

                if needsAuth {
                    self.manager.requestWhenInUseAuthorization()
                } else {
                    self.manager.requestLocation()
                }
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                guard let self, self.pendingRequest?.id == requestID else { return }
                self.manager.stopUpdatingLocation()
                self.finishPendingRequest(
                    with: .failure(.positionUnavailable("Geolocation request was cancelled."))
                )
            }
        }
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = Self.mapStatus(manager.authorizationStatus)
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.authorizationStatus = status

            guard var pending = self.pendingRequest, pending.awaitingAuthorization else {
                return
            }
            switch status {
            case .authorized:
                pending.awaitingAuthorization = false
                self.pendingRequest = pending
                self.manager.requestLocation()
            case .denied, .restricted:
                self.finishPendingRequest(
                    with: .failure(.permissionDenied("Location access denied by macOS."))
                )
            case .notDetermined:
                break
            }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let validLocation = locations.last { loc in
            loc.horizontalAccuracy >= 0
                && loc.coordinate.latitude.isFinite
                && loc.coordinate.longitude.isFinite
        }
        Task { @MainActor [weak self] in
            guard let self else { return }
            guard let validLocation else { return }
            self.finishPendingRequest(with: .success(validLocation))
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        let mappedError: StreamingLocationError
        if let clError = error as? CLError, clError.code == .denied {
            mappedError = .permissionDenied("Location access denied by macOS.")
        } else {
            mappedError = .positionUnavailable("macOS Location Services could not determine your current location.")
        }
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.refreshStatus()
            if self.authorizationStatus == .denied || self.authorizationStatus == .restricted {
                self.finishPendingRequest(
                    with: .failure(.permissionDenied("Location access is denied or restricted for GlassGrid You."))
                )
            } else {
                self.finishPendingRequest(with: .failure(mappedError))
            }
        }
    }

    // MARK: - Helpers

    private func finishPendingRequest(with result: Result<CLLocation, StreamingLocationError>) {
        timeoutTask?.cancel()
        timeoutTask = nil
        guard let pending = pendingRequest else { return }
        pendingRequest = nil
        pending.continuation.resume(returning: result)
    }

    nonisolated private static func mapStatus(_ status: CLAuthorizationStatus) -> StreamingLocationAuthStatus {
        switch status {
        case .notDetermined:
            return .notDetermined
        case .authorizedAlways, .authorizedWhenInUse:
            return .authorized
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .notDetermined
        }
    }
}
