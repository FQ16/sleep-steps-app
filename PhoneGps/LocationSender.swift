import CoreLocation
import Foundation
import Network

/// Streams this phone's GPS to the car screen on the local network.
///
/// Automatic mode (default after the first successful start): the app
/// wakes itself on movement (significant-change + visits, both
/// low-power) and resumes sending in the car without being opened.
/// Battery rule: full sending/high accuracy only while driving and
/// the screen is reachable; still or off-network drops to a cheap
/// watch. iOS cannot open the app just because he got in the car —
/// this relies on Always location + movement monitoring.
final class LocationSender: NSObject, ObservableObject,
                            CLLocationManagerDelegate {
    static let shared = LocationSender()

    @Published var running = false
    @Published var status = "موقوف"
    @Published var speedKmh: Double?
    @Published var accuracyM: Double?
    @Published var lastSent: Date?
    @Published var autoEnabled: Bool =
        UserDefaults.standard.bool(forKey: "autoEnabled")
    @Published var mode: AutoMode.State = .off
    @Published var authorization: CLAuthorizationStatus =
        CLLocationManager().authorizationStatus
    @Published var bleStatus = ""

    private let manager = CLLocationManager()
    private var pairing: Pairing?
    private var lastSendAt: Date = .distantPast
    private var sending = false
    private var pending: CLLocation?
    private let ble = BleAdvertiser()
    private let pathMonitor = NWPathMonitor()
    private var networkUp = true
    private var consecutiveFailures = 0
    private var stillSince: Date?
    private var lastSpeedMps: Double?
    private var armed = false

    override init() {
        super.init()
        manager.delegate = self
        manager.activityType = .automotiveNavigation
        manager.showsBackgroundLocationIndicator = true
        authorization = manager.authorizationStatus
        pairing = Self.savedPairing()
        pathMonitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                guard let self = self else { return }
                let up = path.status == .satisfied
                if up && !self.networkUp {
                    // Back on a network: resume by ourselves.
                    self.consecutiveFailures = 0
                    self.applyMode()
                    if self.pending != nil { self.sendPending() }
                }
                self.networkUp = up
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "phonegps.path"))
    }

    static func savedPairing() -> Pairing? {
        let d = UserDefaults.standard
        guard let host = d.string(forKey: "host"),
              let pin = d.string(forKey: "pin"),
              Pairing.isValidHost(host), Pairing.isValidPin(pin)
        else { return nil }
        let port = d.integer(forKey: "port")
        return Pairing(host: host, port: port > 0 ? port : 8767,
                       pin: pin)
    }

    private func savePairing(_ pairing: Pairing) {
        let d = UserDefaults.standard
        d.set(pairing.host, forKey: "host")
        d.set(pairing.pin, forKey: "pin")
        d.set(pairing.port, forKey: "port")
        self.pairing = pairing
    }

    var needsAlways: Bool {
        authorization == .authorizedWhenInUse
            || authorization == .notDetermined
    }

    func requestPermission() {
        manager.requestAlwaysAuthorization()
    }

    /// Called on every launch, including background launches iOS
    /// makes for location events. Arms the cheap watch if automatic
    /// mode is on; sending resumes on movement by itself.
    func armOnLaunch() {
        guard autoEnabled, pairing != nil, !armed else { return }
        armed = true
        startWatch()
        applyMode()
    }

    private func startWatch() {
        manager.allowsBackgroundLocationUpdates = true
        // Low-power wake-ups: significant change + visits.
        manager.startMonitoringSignificantLocationChanges()
        manager.startMonitoringVisits()
    }

    private func stopWatch() {
        manager.stopMonitoringSignificantLocationChanges()
        manager.stopMonitoringVisits()
    }

    /// Manual start. First successful send turns automatic mode on
    /// by default so he never has to open the app again.
    func start(pairing: Pairing) {
        savePairing(pairing)
        if needsAlways { requestPermission() }
        armed = true
        startWatch()
        running = true
        consecutiveFailures = 0
        stillSince = nil
        applyMode(forceSending: true)
        status = "جارٍ الإرسال — طفّ شاشة جوالك عادي ويكمل"
    }

    /// Full stop: automatic mode off until he starts it again.
    func stop() {
        setAuto(false)
        ble.stop()
        bleStatus = ""
        manager.stopUpdatingLocation()
        stopWatch()
        armed = false
        running = false
        speedKmh = nil
        mode = .off
        status = "موقوف — التلقائي مطفي لين تشغّله"
    }

    func setAuto(_ on: Bool) {
        autoEnabled = on
        UserDefaults.standard.set(on, forKey: "autoEnabled")
        if on {
            armed = true
            startWatch()
            applyMode()
        } else if !running {
            stopWatch()
            manager.stopUpdatingLocation()
            mode = .off
        }
    }

    /// Apply accuracy/sending for the decided state. High accuracy
    /// and 1s sends only in `.sending`; everything else is cheap.
    private func applyMode(forceSending: Bool = false) {
        let stillFor = stillSince.map { Date().timeIntervalSince($0) }
            ?? 0
        var next = AutoMode.decide(
            autoEnabled: autoEnabled || running,
            paired: pairing != nil,
            driving: AutoMode.isDriving(speedMps: lastSpeedMps),
            stillFor: stillFor,
            screenReachable: networkUp,
            consecutiveFailures: consecutiveFailures)
        if forceSending { next = .sending }
        mode = next
        switch next {
        case .sending:
            manager.desiredAccuracy =
                kCLLocationAccuracyBestForNavigation
            manager.distanceFilter = kCLDistanceFilterNone
            manager.pausesLocationUpdatesAutomatically = false
            manager.allowsBackgroundLocationUpdates = true
            manager.startUpdatingLocation()
            if let pairing = pairing {
                ble.onStatus = { [weak self] text in
                    self?.bleStatus = text
                }
                ble.start(pin: pairing.pin)
            }
            running = true
        case .waitingNetwork, .still, .monitoring:
            // Cheap watch: coarse accuracy, big distance filter,
            // system may pause. Movement wakes us back up.
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            manager.distanceFilter = 50
            manager.pausesLocationUpdatesAutomatically = true
            manager.allowsBackgroundLocationUpdates = true
            manager.startUpdatingLocation()
            ble.stop()
            bleStatus = ""
        case .off:
            manager.stopUpdatingLocation()
            ble.stop()
            bleStatus = ""
        }
        if autoEnabled || running {
            status = AutoMode.label(next)
        }
    }

    func locationManagerDidChangeAuthorization(
        _ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        if authorization == .authorizedAlways {
            armOnLaunch()
        } else if authorization == .denied
                    || authorization == .restricted {
            status = "الموقع مرفوض — اسمح به «دائمًا» من الإعدادات"
        }
    }

    func locationManager(_ manager: CLLocationManager,
                         didUpdateLocations locations: [CLLocation]) {
        guard autoEnabled || running,
              let location = locations.last,
              location.horizontalAccuracy >= 0,
              location.horizontalAccuracy <= 200 else { return }
        accuracyM = location.horizontalAccuracy
        if location.speed >= 0 {
            lastSpeedMps = location.speed
            speedKmh = location.speed * 3.6
        }
        if AutoMode.isStill(speedMps: lastSpeedMps) {
            if stillSince == nil { stillSince = Date() }
        } else {
            stillSince = nil
        }
        let wasMode = mode
        applyMode()
        // Send only while actually sending, or as a rare probe
        // while waiting for the screen's network.
        let probeDue = Date().timeIntervalSince(lastSendAt)
            >= AutoMode.probeIntervalSeconds
        guard mode == .sending
                || (mode == .waitingNetwork && probeDue)
                || wasMode != mode else { return }
        pending = location
        if !sending && Date().timeIntervalSince(lastSendAt) >= 1 {
            sendPending()
        }
    }

    func locationManager(_ manager: CLLocationManager,
                         didVisit visit: CLVisit) {
        // Arriving/leaving a place wakes us: re-evaluate and, if
        // moving, sending resumes without opening the app.
        stillSince = nil
        applyMode()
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
        if mode == .sending { ble.send(body: body) }
        request.httpBody = body.data(using: .utf8)
        URLSession.shared.dataTask(with: request) { [weak self] _, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.sending = false
                if error == nil,
                   let http = response as? HTTPURLResponse,
                   http.statusCode == 200 {
                    self.lastSent = Date()
                    self.consecutiveFailures = 0
                    if !self.autoEnabled {
                        // First successful start: automatic on by
                        // default from now on.
                        self.setAuto(true)
                    }
                    self.status = AutoMode.label(.sending)
                } else {
                    self.consecutiveFailures += 1
                    self.applyMode()
                }
                if self.pending != nil
                    && (self.autoEnabled || self.running) {
                    self.sendPending()
                }
            }
        }.resume()
    }
}
