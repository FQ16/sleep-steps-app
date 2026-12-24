import XCTest

final class PairingTests: XCTestCase {
    func testParseBarcode() {
        let parsed = Pairing.parse("phonegps://192.168.43.1:8767/123456")
        XCTAssertEqual(parsed,
                       Pairing(host: "192.168.43.1", port: 8767,
                               pin: "123456"))
        XCTAssertEqual(parsed?.fixURL?.absoluteString,
                       "http://192.168.43.1:8767/123456/fix")
    }

    func testRejectGarbage() {
        XCTAssertNil(Pairing.parse("https://example.com"))
        XCTAssertNil(Pairing.parse("phonegps://999.1.1.1:8767/123456"))
        XCTAssertNil(Pairing.parse("phonegps://192.168.1.1:8767/12345"))
        XCTAssertNil(Pairing.parse("phonegps://192.168.1.1:0/123456"))
        XCTAssertNil(Pairing.parse("phonegps://192.168.1.1/123456"))
        XCTAssertNil(Pairing.parse(""))
    }

    func testHostAndPinValidation() {
        XCTAssertTrue(Pairing.isValidHost("10.0.0.5"))
        XCTAssertFalse(Pairing.isValidHost("10.0.0"))
        XCTAssertFalse(Pairing.isValidHost("10.0.0.256"))
        XCTAssertFalse(Pairing.isValidHost("a.b.c.d"))
        XCTAssertTrue(Pairing.isValidPin("000001"))
        XCTAssertFalse(Pairing.isValidPin("12345a"))
    }

    func testFixBody() {
        XCTAssertEqual(
            Pairing.fixBody(lat: 26.35, lng: 43.97, speedMps: 10,
                            headingDeg: 90, accuracyM: 5,
                            timestampMs: 1700000000000),
            "26.3500000,43.9700000,10.000000,90.000000,5.0,1700000000000")
        XCTAssertEqual(
            Pairing.fixBody(lat: 26.35, lng: 43.97, speedMps: nil,
                            headingDeg: nil, accuracyM: 8,
                            timestampMs: 1),
            "26.3500000,43.9700000,,,8.0,1")
    }
}
