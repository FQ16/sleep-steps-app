import Foundation

/// Pairing data shown as a barcode on the car screen:
/// `phonegps://192.168.43.1:8767/123456`
/// Pure logic so it is unit-tested.
struct Pairing: Equatable {
    var host: String
    var port: Int
    var pin: String

    static func parse(_ text: String) -> Pairing? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("phonegps://") else { return nil }
        let rest = String(trimmed.dropFirst("phonegps://".count))
        let parts = rest.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let hostPort = parts[0].split(separator: ":")
        guard hostPort.count == 2, let port = Int(hostPort[1]),
              (1...65535).contains(port) else { return nil }
        let host = String(hostPort[0])
        let pin = String(parts[1])
        guard isValidHost(host), isValidPin(pin) else { return nil }
        return Pairing(host: host, port: port, pin: pin)
    }

    static func isValidHost(_ host: String) -> Bool {
        let octets = host.split(separator: ".")
        guard octets.count == 4 else { return false }
        return octets.allSatisfy { part in
            guard let value = Int(part), (0...255).contains(value),
                  String(value) == String(part) else { return false }
            return true
        }
    }

    static func isValidPin(_ pin: String) -> Bool {
        pin.count == 6 && pin.allSatisfy { $0.isNumber }
    }

    var fixURL: URL? {
        URL(string: "http://\(host):\(port)/\(pin)/fix")
    }

    /// Wire format shared with the car screen:
    /// lat,lng,speedMps,headingDeg,accuracyM,phoneTsMs
    /// Empty speed/heading when the phone does not report them;
    /// the screen derives speed from position change then.
    static func fixBody(lat: Double, lng: Double,
                        speedMps: Double?, headingDeg: Double?,
                        accuracyM: Double, timestampMs: Int64) -> String {
        func field(_ value: Double?) -> String {
            guard let value = value, value.isFinite else { return "" }
            return String(format: "%.6f", value)
        }
        return [String(format: "%.7f", lat),
                String(format: "%.7f", lng),
                field(speedMps), field(headingDeg),
                String(format: "%.1f", accuracyM),
                String(timestampMs)].joined(separator: ",")
    }
}
