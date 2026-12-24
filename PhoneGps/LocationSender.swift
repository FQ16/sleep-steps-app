import CoreLocation
import Foundation

/// Streams this phone's GPS to the car screen on the local network.
/// Background location (Always authorization + location background
/// mode) keeps it sending with the phone screen off — the whole
/// point of the companion app; a browser page stops on lock.
final class LocationSender: NSObject, ObservableObject,
                            CLLocationManagerDelegate {
    @Published var running = false
    @Published var status = "موقوف"
    @Published var speedKmh: Double?
    @Published var accuracyM: Double?
    @Published var lastSent: Date?
    @Published var authorization: CLAuthorizationStatus =
        CLLocationManager().authorizationStatus

    private let manager = CLLocationManager()
    private var pairing: Pairing?
    private var lastSendAt: Date = .distantPast
    private var sending = false
    private var pending: CLLocation?
    private let ble = BleAdvertiser()
    @Published var bleStatus = ""

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        manager.activityType = .automotiveNavigation
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
        authorization = manager.authorizationStatus
    }

    var needsAlways: Bool {
        authorization == .authorizedWhenInUse
            || authorization == .notDetermined
    }

    func requestPermission() {
        // Always is what lets sending continue with the screen off.
        manager.requestAlwaysAuthorization()
    }

    func start(pairing: Pairing) {
        self.pairing = pairing
        if authorization == .notDetermined
            || authorization == .authorizedWhenInUse {
            requestPermission()
        }
        // Must be set after authorization is granted at least once;
        // setting it early is harmless and takes effect on grant.
        manager.allowsBackgroundLocationUpdates = true
        manager.startUpdatingLocation()
        ble.onStatus = { [weak self] text in self?.bleStatus = text }
        ble.start(pin: pairing.pin)
        running = true
        status = "جارٍ الإرسال — طفّ شاشة جوالك عادي ويكمل"
    }

    func stop() {
        ble.stop()
        bleStatus = ""
        manager.stopUpdatingLocation()
        running = false
        speedKmh = nil
        status = "موقوف"
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        if running {
            manager.allowsBackgroundLocationUpdates = true
            if authorization == .denied || authorization == .restricted {
                status = "الموقع مرفوض — اسمح به «دائمًا» من الإعدادات"
            }
        }
    }

    func locationManager(_ manager: CLLocationManager,
                         didUpdateLocations locations: [CLLocation]) {
        guard running, let location = locations.last,
              location.horizontalAccuracy >= 0,
              location.horizontalAccuracy <= 200 else { return }
        accuracyM = location.horizontalAccuracy
        if location.speed >= 0 {
            speedKmh = location.speed * 3.6
        }
        // At most one send per second; keep only the newest fix.
        pending = location
        if !sending && Date().timeIntervalSince(lastSendAt) >= 1 {
            sendPending()
        }
    }

    func locationManager(_ manager: CLLocationManager,
                         didFailWithError error: Error) {
        if running {
            status = "تعذّر أخذ الموقع — تأكد أن الموقع شغال"
        }
    }

    private func sendPending() {
        guard let pairing = pairing, let url = pairing.fixURL,
              let location = pending else { return }
        pending = nil
        sending = true
        lastSendAt = Date()
        var request = URLRequest(url: url, timeoutInterval: 5)
        request.httpMethod = "POST"
        request.setValue("text/plain", forHTTPHeaderField: "Content-Type")
        let body = Pairing.fixBody(
            lat: location.coordinate.latitude,
            lng: location.coordinate.longitude,
            speedMps: location.speed >= 0 ? location.speed : nil,
            headingDeg: location.course >= 0 ? location.course : nil,
            accuracyM: location.horizontalAccuracy,
            timestampMs: Int64(location.timestamp.timeIntervalSince1970
                               * 1000))
        ble.send(body: body)
        request.httpBody = body.data(using: .utf8)
        URLSession.shared.dataTask(with: request) { [weak self] _, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.sending = false
                if error == nil,
                   let http = response as? HTTPURLResponse,
                   http.statusCode == 200 {
                    self.lastSent = Date()
                    self.status = "يُرسل لشاشة السيارة ✓"
                } else {
                    self.status = "ما وصل للشاشة — تأكد أن الجوال والشاشة"
                        + " بنفس الشبكة وأن الاستقبال شغال"
                }
                if self.pending != nil && self.running {
                    self.sendPending()
                }
            }
        }.resume()
    }
}
