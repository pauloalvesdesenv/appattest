import Combine
import CoreLocation
import Darwin
import Foundation
import Network
import UIKit

protocol RiskDataServicing {
    func load() -> AnyPublisher<DevicePayload.RiskData, Never>
}

struct RiskDataService: RiskDataServicing {
    func load() -> AnyPublisher<DevicePayload.RiskData, Never> {
        Future { promise in
            Task {
                let data = await Self.read()
                promise(.success(data))
            }
        }
        .eraseToAnyPublisher()
    }

    private static func read() async -> DevicePayload.RiskData {
        let info = Bundle.main.infoDictionary
        let location = await OneShotLocation().read()
        let reading = location?.horizontalAccuracy
        let osVersion = await MainActor.run { UIDevice.current.systemVersion }
        return DevicePayload.RiskData(
            bundleId: Bundle.main.bundleIdentifier ?? "",
            appVersion: info?["CFBundleShortVersionString"] as? String ?? "",
            osVersion: osVersion,
            deviceModel: machineIdentifier(),
            deviceManufacturer: "Apple",
            networkType: await networkType(),
            carrier: nil,
            latitude: location?.coordinate.latitude,
            longitude: location?.coordinate.longitude,
            accuracy: reading.flatMap { $0 >= 0 ? $0 : nil },
            timezone: TimeZone.current.identifier,
            language: Locale.preferredLanguages.first ?? Locale.current.identifier,
            deviceTimestamp: timestamp()
        )
    }

    private static func machineIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        return withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) {
                String(cString: $0)
            }
        }
    }

    private static func networkType() async -> String {
        let monitor = NWPathMonitor()
        let path = await withCheckedContinuation { (continuation: CheckedContinuation<NWPath, Never>) in
            let gate = ResumeOnce()
            let queue = DispatchQueue(label: "risk-data.network")
            monitor.pathUpdateHandler = { path in
                let shouldResume = gate.claim()
                monitor.cancel()
                if shouldResume {
                    continuation.resume(returning: path)
                }
            }
            monitor.start(queue: queue)
        }
        if path.usesInterfaceType(.wifi) { return "WIFI" }
        if path.usesInterfaceType(.cellular) { return "CELLULAR" }
        return "OTHER"
    }

    private static func timestamp() -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: Date())
    }
}

private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var resumed = false

    func claim() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if resumed { return false }
        resumed = true
        return true
    }
}

private final class OneShotLocation: NSObject, CLLocationManagerDelegate {
    private var manager: CLLocationManager?
    private var continuation: CheckedContinuation<CLLocation?, Never>?
    private var finished = false
    private var askedForFix = false

    func read() async -> CLLocation? {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                let manager = CLLocationManager()
                self.manager = manager
                self.continuation = continuation
                manager.delegate = self
                manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
                self.handle(manager.authorizationStatus, manager: manager)
                DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                    self.finish(nil)
                }
            }
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        handle(manager.authorizationStatus, manager: manager)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        manager.stopUpdatingLocation()
        finish(locations.last)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let code = (error as? CLError)?.code
        guard code != .locationUnknown else { return }
        manager.stopUpdatingLocation()
        finish(nil)
    }

    private func handle(_ status: CLAuthorizationStatus, manager: CLLocationManager) {
        switch status {
        case .authorizedAlways, .authorizedWhenInUse:
            guard !askedForFix else { return }
            askedForFix = true
            DispatchQueue.main.async {
                manager.startUpdatingLocation()
            }
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            finish(nil)
        default:
            break
        }
    }

    private func finish(_ location: CLLocation?) {
        guard !finished else { return }
        finished = true
        manager?.stopUpdatingLocation()
        manager?.delegate = nil
        continuation?.resume(returning: location)
        continuation = nil
    }
}
