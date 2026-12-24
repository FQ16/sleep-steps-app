import CoreBluetooth
import Foundation

/// Optional BLE channel beside Wi-Fi (the reliable base): this app
/// is the peripheral advertising our service, the car screen is the
/// central reading fix notifications. iPhones give no classic SPP
/// to ordinary apps, so BLE is the only Bluetooth route — and many
/// MTCB head units cannot use it at all, which the car screen
/// reports honestly. Payload: "PIN:lat,lng,...\n" in 20-byte
/// chunks (Android 4.4 default MTU).
final class BleAdvertiser: NSObject, CBPeripheralManagerDelegate {
    static let serviceUUID = CBUUID(
        string: "8f3a0001-4b2c-4e1a-9c5d-1a2b3c4d5e6f")
    static let characteristicUUID = CBUUID(
        string: "8f3a0002-4b2c-4e1a-9c5d-1a2b3c4d5e6f")

    private var manager: CBPeripheralManager?
    private var characteristic: CBMutableCharacteristic?
    private var pin = ""
    private var queue: [Data] = []
    private(set) var advertising = false
    var onStatus: ((String) -> Void)?

    func start(pin: String) {
        self.pin = pin
        if manager == nil {
            manager = CBPeripheralManager(delegate: self, queue: .main)
        } else if manager?.state == .poweredOn {
            publish()
        }
    }

    func stop() {
        manager?.stopAdvertising()
        manager?.removeAllServices()
        advertising = false
        queue.removeAll()
    }

    func send(body: String) {
        guard advertising, let manager = manager,
              let characteristic = characteristic else { return }
        let line = "\(pin):\(body)\n"
        var data = Data(line.utf8)
        while !data.isEmpty {
            let chunk = data.prefix(20)
            queue.append(Data(chunk))
            data = Data(data.dropFirst(chunk.count))
        }
        flush(manager: manager, characteristic: characteristic)
    }

    private func flush(manager: CBPeripheralManager,
                       characteristic: CBMutableCharacteristic) {
        while let next = queue.first {
            if manager.updateValue(next, for: characteristic,
                                   onSubscribedCentrals: nil) {
                queue.removeFirst()
            } else {
                return // wait for peripheralManagerIsReady
            }
        }
    }

    private func publish() {
        guard let manager = manager, !advertising else { return }
        let characteristic = CBMutableCharacteristic(
            type: Self.characteristicUUID,
            properties: [.notify, .read],
            value: nil,
            permissions: [.readable])
        self.characteristic = characteristic
        let service = CBMutableService(type: Self.serviceUUID,
                                       primary: true)
        service.characteristics = [characteristic]
        manager.add(service)
        manager.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [Self.serviceUUID],
            CBAdvertisementDataLocalNameKey: "PhoneGps"])
        advertising = true
        onStatus?("البلوتوث يعلن — شغّله من شاشة السيارة")
    }

    func peripheralManagerDidUpdateState(
        _ peripheral: CBPeripheralManager) {
        switch peripheral.state {
        case .poweredOn:
            publish()
        case .poweredOff:
            advertising = false
            onStatus?("بلوتوث الجوال مقفل")
        case .unauthorized:
            advertising = false
            onStatus?("اسمح بالبلوتوث للتطبيق من إعدادات الجوال")
        default:
            break
        }
    }

    func peripheralManagerIsReady(
        toUpdateSubscribers peripheral: CBPeripheralManager) {
        if let characteristic = characteristic {
            flush(manager: peripheral, characteristic: characteristic)
        }
    }
}
