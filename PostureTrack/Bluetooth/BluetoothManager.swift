//
//  BluetoothManager.swift
//  PostureTrack
//
//  Created by Jiatong Li on 11/13/26.
//



import Foundation
import CoreBluetooth
import Combine

final class BluetoothManager: NSObject,
                              ObservableObject,
                              CBCentralManagerDelegate,
                              CBPeripheralDelegate {

    private let serviceUUID =
        CBUUID(string: "12345678-1234-1234-1234-1234567890AB")

    private let characteristicUUID =
        CBUUID(string: "12345678-1234-1234-1234-1234567890AC")

    private let syncExchangeCount = 8
    private let syncTimeoutSeconds = 3.0

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var sensorCharacteristic: CBCharacteristic?

    private var receiveBuffer = Data()

    private struct SyncExchange {
        let sequence: Int
        let phoneSendMs: Double
        let mcuReceiveMs: Double
        let mcuSendMs: Double
        let phoneReceiveMs: Double

        var adjustedRoundTripMs: Double {
            (phoneReceiveMs - phoneSendMs)
                - (mcuSendMs - mcuReceiveMs)
        }

        var clockOffsetMs: Double {
            let phoneMidpoint =
                (phoneSendMs + phoneReceiveMs) / 2.0

            let mcuMidpoint =
                (mcuReceiveMs + mcuSendMs) / 2.0

            return phoneMidpoint - mcuMidpoint
        }
    }

    private var syncExchanges: [SyncExchange] = []
    private var nextSyncSequence = 0
    private var activeSyncSequence: Int?
    private var activeSyncSendMs: Double?
    private var syncCompletion: ((Bool) -> Void)?

    private var syncTimeoutToken = UUID()

    // MARK: - Published properties

    @Published var isConnected = false
    @Published var status = "Bluetooth not initialized"
    @Published var latestSample: MCUSample?

    // Diagnostic counters
    @Published var sampleCount = 0
    @Published var notificationCount = 0
    @Published var malformedRowCount = 0

    @Published private(set) var isSynchronizing = false
    @Published private(set) var mcuClockOffsetMs: Double = 0
    @Published private(set) var syncRoundTripMs: Double = 0

    var onSample: ((MCUSample) -> Void)?

    // MARK: - Initialization

    override init() {
        super.init()

        central = CBCentralManager(
            delegate: self,
            queue: .main
        )
    }

    // MARK: - Bluetooth connection

    func startScanning() {
        guard central.state == .poweredOn else {
            status = "Bluetooth is not ready"
            return
        }

        status = "Searching for PostureTrack..."

        central.scanForPeripherals(
            withServices: [serviceUUID],
            options: nil
        )
    }

    func disconnect() {
        if let peripheral = peripheral {
            central.cancelPeripheralConnection(peripheral)
        }
    }

    func centralManagerDidUpdateState(
        _ central: CBCentralManager
    ) {
        switch central.state {
        case .poweredOn:
            status = "Bluetooth ready"

        case .poweredOff:
            status = "Bluetooth is off"

        case .unauthorized:
            status = "Bluetooth permission denied"

        case .unsupported:
            status = "Bluetooth unsupported"

        default:
            status = "Bluetooth unavailable"
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        self.peripheral = peripheral
        peripheral.delegate = self

        status = "Connecting..."
        central.stopScan()
        central.connect(peripheral, options: nil)
    }

    func centralManager(
        _ central: CBCentralManager,
        didConnect peripheral: CBPeripheral
    ) {
        status = "Connected to PostureTrack"
        isConnected = true
        receiveBuffer.removeAll()

        // Reset diagnostic counters for a new connection
        sampleCount = 0
        notificationCount = 0
        malformedRowCount = 0

        peripheral.discoverServices([serviceUUID])
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        isConnected = false
        status = "Connection failed"
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        isConnected = false
        sensorCharacteristic = nil

        finishSynchronization(success: false)

        status = "Disconnected"
    }

    // MARK: - Discover service and characteristic

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverServices error: Error?
    ) {
        guard let services = peripheral.services else {
            return
        }

        for service in services where service.uuid == serviceUUID {
            peripheral.discoverCharacteristics(
                [characteristicUUID],
                for: service
            )
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard let characteristics = service.characteristics else {
            return
        }

        for characteristic in characteristics
        where characteristic.uuid == characteristicUUID {

            sensorCharacteristic = characteristic

            peripheral.setNotifyValue(
                true,
                for: characteristic
            )

            status = "Subscribing to sensor data..."
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        if let error = error {
            status = "Notification error: \(error.localizedDescription)"
            return
        }

        if characteristic.isNotifying {
            status = "Receiving sensor notifications"
        }
    }

    // MARK: - Synchronization

    /// Call this before every recording.
    func synchronize(completion: @escaping (Bool) -> Void) {

        guard isConnected,
              let characteristic = sensorCharacteristic,
              characteristic.properties.contains(.write) else {

            status = "BLE characteristic does not support writes"
            completion(false)
            return
        }

        guard !isSynchronizing else {
            completion(false)
            return
        }

        syncExchanges.removeAll()
        nextSyncSequence = 0

        syncCompletion = completion
        isSynchronizing = true

        status = "Synchronizing sensor clocks..."

        sendNextSyncRequest()
    }

    private func sendNextSyncRequest() {

        guard isSynchronizing else {
            return
        }

        guard nextSyncSequence < syncExchangeCount else {
            finishSynchronization(success: true)
            return
        }

        guard let peripheral = peripheral,
              let characteristic = sensorCharacteristic else {
            finishSynchronization(success: false)
            return
        }

        let sequence = nextSyncSequence
        nextSyncSequence += 1

        let sendTimeMs =
            ProcessInfo.processInfo.systemUptime * 1000.0

        activeSyncSequence = sequence
        activeSyncSendMs = sendTimeMs

        let command = "SYNC,\(sequence)\n"

        guard let data = command.data(using: .utf8) else {
            finishSynchronization(success: false)
            return
        }

        let timeoutToken = UUID()
        syncTimeoutToken = timeoutToken

        peripheral.writeValue(
            data,
            for: characteristic,
            type: .withResponse
        )

        DispatchQueue.main.asyncAfter(
            deadline: .now() + syncTimeoutSeconds
        ) { [weak self] in

            guard let self = self,
                  self.isSynchronizing,
                  self.syncTimeoutToken == timeoutToken else {
                return
            }

            self.status = "Clock synchronization timed out"
            self.finishSynchronization(success: false)
        }
    }

    private func parseSyncResponse(_ line: String) {

        let fields = line.split(separator: ",")

        guard fields.count == 4,
              fields[0] == "SYNC",
              let sequence = Int(fields[1]),
              let mcuReceiveMs = Double(fields[2]),
              let mcuSendMs = Double(fields[3]),
              let activeSequence = activeSyncSequence,
              let phoneSendMs = activeSyncSendMs,
              sequence == activeSequence else {
            return
        }

        let phoneReceiveMs =
            ProcessInfo.processInfo.systemUptime * 1000.0

        let exchange = SyncExchange(
            sequence: sequence,
            phoneSendMs: phoneSendMs,
            mcuReceiveMs: mcuReceiveMs,
            mcuSendMs: mcuSendMs,
            phoneReceiveMs: phoneReceiveMs
        )

        guard exchange.adjustedRoundTripMs >= 0 else {
            finishSynchronization(success: false)
            return
        }

        syncExchanges.append(exchange)

        activeSyncSequence = nil
        activeSyncSendMs = nil

        // Invalidate the previous request's timeout.
        syncTimeoutToken = UUID()

        sendNextSyncRequest()
    }

    private func finishSynchronization(success: Bool) {

        guard isSynchronizing else {
            return
        }

        isSynchronizing = false

        if success && !syncExchanges.isEmpty {

            // Choose the exchange least affected by BLE latency.
            let bestExchange = syncExchanges.min {
                $0.adjustedRoundTripMs < $1.adjustedRoundTripMs
            }!

            mcuClockOffsetMs = bestExchange.clockOffsetMs
            syncRoundTripMs = bestExchange.adjustedRoundTripMs

            status = "Clock synchronized"

            let callback = syncCompletion
            syncCompletion = nil
            callback?(true)

        } else {

            status = "Clock synchronization failed"

            let callback = syncCompletion
            syncCompletion = nil
            callback?(false)
        }
    }

    /// Converts a XIAO millis() timestamp to iPhone uptime milliseconds.
    func convertMCUTimestampToPhoneUptimeMs(
        _ mcuTimestampMs: Double
    ) -> Double {

        mcuTimestampMs + mcuClockOffsetMs
    }

    // MARK: - Incoming notifications

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil,
              let data = characteristic.value else {
            return
        }

        // Count every BLE notification received.
        notificationCount += 1

        // Append incoming bytes to the buffer.
        receiveBuffer.append(data)

        // Extract complete newline-terminated rows.
        while let newlineIndex = receiveBuffer.firstIndex(of: 10) {

            let lineData = receiveBuffer.subdata(
                in: 0..<newlineIndex
            )

            receiveBuffer.removeSubrange(
                0...newlineIndex
            )

            guard let line = String(
                data: lineData,
                encoding: .utf8
            )?.trimmingCharacters(in: .whitespacesAndNewlines) else {
                continue
            }

            if line.hasPrefix("SYNC,") {
                parseSyncResponse(line)
            } else {
                parseRow(line)
            }
        }
    }

    // MARK: - Parse MCU sensor data

    private func parseRow(_ line: String) {

        let fields = line
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: ",", omittingEmptySubsequences: false)

        // A valid sensor row must contain exactly 13 fields.
        guard fields.count == 13 else {
            malformedRowCount += 1
            return
        }

        let values = fields.compactMap {
            Double($0.trimmingCharacters(in: .whitespaces))
        }

        // All 13 fields must be numeric.
        guard values.count == 13 else {
            malformedRowCount += 1
            return
        }

        let sample = MCUSample(
            timestampMs: values[0],
            axUpper: values[1],
            ayUpper: values[2],
            azUpper: values[3],
            gxUpper: values[4],
            gyUpper: values[5],
            gzUpper: values[6],
            axLower: values[7],
            ayLower: values[8],
            azLower: values[9],
            gxLower: values[10],
            gyLower: values[11],
            gzLower: values[12],
            phoneReceiveTime: ProcessInfo.processInfo.systemUptime
        )

        latestSample = sample

        // Count only successfully reconstructed sensor rows.
        sampleCount += 1

        onSample?(sample)
    }
}
