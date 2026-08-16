//
//  BLEManager.swift
//  HORUS ARM
//
//  CoreBluetooth central for the EEZYbotARM MK2 controller board.
//
//  Everything runs on the main queue: the CBCentralManager is created with
//  `queue: .main`, so every delegate callback — and therefore every mutation of
//  a @Published property — already happens on the main thread.
//

import Foundation
import CoreBluetooth
import Combine

// MARK: - State

enum BLEConnectionState: Equatable {
    case unknown
    case unsupported
    case unauthorized
    case poweredOff
    case disconnected
    case scanning
    case connecting
    case connected

    var isConnected: Bool { self == .connected }
    var isBusy: Bool { self == .scanning || self == .connecting }

    /// True when the radio is usable and the user may start a connection.
    var canStartConnection: Bool {
        self == .disconnected || self == .unknown
    }

    var localizationKey: String {
        switch self {
        case .unknown: return "status_unknown"
        case .unsupported: return "status_unsupported"
        case .unauthorized: return "status_unauthorized"
        case .poweredOff: return "status_powered_off"
        case .disconnected: return "status_disconnected"
        case .scanning: return "status_scanning"
        case .connecting: return "status_connecting"
        case .connected: return "status_connected"
        }
    }
}

/// A user-presentable failure. The localization key resolves to an Arabic or
/// English explanation; `detail` carries the raw system text for diagnostics.
struct BLEFailure: Equatable, Identifiable {
    let id = UUID()
    let localizationKey: String
    let detail: String?

    static func == (lhs: BLEFailure, rhs: BLEFailure) -> Bool {
        lhs.localizationKey == rhs.localizationKey && lhs.detail == rhs.detail
    }

    static let bluetoothOff = BLEFailure(localizationKey: "error_bluetooth_off", detail: nil)
    static let unauthorized = BLEFailure(localizationKey: "error_unauthorized", detail: nil)
    static let unsupported = BLEFailure(localizationKey: "error_unsupported", detail: nil)
    static let deviceNotFound = BLEFailure(localizationKey: "error_device_not_found", detail: nil)
    static let connectionTimeout = BLEFailure(localizationKey: "error_connection_timeout", detail: nil)
    static let serviceMissing = BLEFailure(localizationKey: "error_service_missing", detail: nil)
    static let characteristicMissing = BLEFailure(localizationKey: "error_characteristic_missing", detail: nil)
    static let notificationsFailed = BLEFailure(localizationKey: "error_notifications_failed", detail: nil)

    static func connectionFailed(_ detail: String?) -> BLEFailure {
        BLEFailure(localizationKey: "error_connection_failed", detail: detail)
    }

    static func discoveryFailed(_ detail: String?) -> BLEFailure {
        BLEFailure(localizationKey: "error_discovery_failed", detail: detail)
    }

    static func writeFailed(_ detail: String?) -> BLEFailure {
        BLEFailure(localizationKey: "error_write_failed", detail: detail)
    }

    static func unexpectedDisconnect(_ detail: String?) -> BLEFailure {
        BLEFailure(localizationKey: "error_unexpected_disconnect", detail: detail)
    }
}

/// Coarse link quality derived from smoothed RSSI. Deliberately not a distance.
enum SignalQuality: Int, Equatable {
    case unknown = 0
    case weak = 1
    case fair = 2
    case good = 3
    case excellent = 4

    static func from(rssi: Double?) -> SignalQuality {
        guard let rssi, rssi < 0 else { return .unknown }
        if rssi >= -55 { return .excellent }
        if rssi >= -68 { return .good }
        if rssi >= -80 { return .fair }
        return .weak
    }

    var localizationKey: String {
        switch self {
        case .unknown: return "signal_unknown"
        case .weak: return "signal_weak"
        case .fair: return "signal_fair"
        case .good: return "signal_good"
        case .excellent: return "signal_excellent"
        }
    }

    /// Number of filled bars out of four.
    var bars: Int { max(0, rawValue) }
}

// MARK: - Manager

final class BLEManager: NSObject, ObservableObject {

    // Nordic UART Service as exposed by the ESP32 firmware.
    static let serviceUUID = CBUUID(string: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E")
    static let rxCharacteristicUUID = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E")
    static let txCharacteristicUUID = CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E")
    static let targetPeripheralName = "EEZYbotARM-MK2"

    static let lastPeripheralKey = "horus.ble.lastPeripheral.v1"

    private static let scanTimeout: TimeInterval = 15
    private static let connectTimeout: TimeInterval = 10
    private static let rescanDelay: TimeInterval = 1.5
    private static let namedDeviceGraceInterval: TimeInterval = 1.5
    private static let rssiInterval: TimeInterval = 2
    private static let maximumQueuedCommands = 32

    // MARK: Published state

    @Published private(set) var state: BLEConnectionState = .unknown
    /// True once the RX characteristic is writable and TX notifications are on.
    @Published private(set) var isReadyToSend = false
    @Published private(set) var peripheralName: String?
    @Published private(set) var peripheralIdentifier: String?
    @Published private(set) var rssi: Int?
    @Published private(set) var smoothedRSSI: Double?
    @Published private(set) var signalQuality: SignalQuality = .unknown
    @Published private(set) var lastReceivedLine: String = ""
    @Published private(set) var lastSentCommand: String = ""
    @Published private(set) var commandsPerSecond: Double = 0
    @Published private(set) var connectedSince: Date?
    @Published private(set) var queuedCommandCount: Int = 0
    @Published var lastFailure: BLEFailure?

    /// Every complete, parsed line received from the ESP32.
    let responses = PassthroughSubject<ArmResponse, Never>()

    // The published properties above are `private(set)`, which also restricts
    // their `$` projections. These expose them for observers in other files.

    var statePublisher: AnyPublisher<BLEConnectionState, Never> {
        $state.eraseToAnyPublisher()
    }

    var readinessPublisher: AnyPublisher<Bool, Never> {
        $isReadyToSend.eraseToAnyPublisher()
    }

    // MARK: Private state

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var rxCharacteristic: CBCharacteristic?
    private var txCharacteristic: CBCharacteristic?

    private var outgoing: [ArmCommand] = []
    private var awaitingWriteResponse = false

    /// Set while the user asked to disconnect, which suppresses auto-rescan.
    private var userInitiatedDisconnect = false
    /// Set once the app has been started, so state changes can resume work.
    private var hasStarted = false
    /// A peripheral advertising the service but not carrying the exact name.
    private var fallbackCandidate: CBPeripheral?

    private var scanTimeoutTimer: Timer?
    private var connectTimeoutTimer: Timer?
    private var reconnectTimer: Timer?
    private var fallbackTimer: Timer?
    private var rssiTimer: Timer?
    private var rateTimer: Timer?

    private var assembler = LineAssembler()
    private var writeTimestamps: [TimeInterval] = []
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        super.init()
    }

    deinit {
        // Timers are the only strong references back to self; break them all.
        scanTimeoutTimer?.invalidate()
        connectTimeoutTimer?.invalidate()
        reconnectTimer?.invalidate()
        fallbackTimer?.invalidate()
        rssiTimer?.invalidate()
        rateTimer?.invalidate()
        if let central, central.isScanning { central.stopScan() }
        if let peripheral {
            peripheral.delegate = nil
            central?.cancelPeripheralConnection(peripheral)
        }
    }

    // MARK: - Lifecycle

    /// Creates the central manager. Called once, from the app's root view.
    /// Creating the manager is what triggers the iOS Bluetooth permission
    /// prompt, so `NSBluetoothAlwaysUsageDescription` must be present.
    func start() {
        guard central == nil else { return }
        hasStarted = true
        central = CBCentralManager(delegate: self,
                                   queue: .main,
                                   options: [CBCentralManagerOptionShowPowerAlertKey: true])
        startRateTimer()
    }

    // MARK: - User actions

    /// Connect: reuse the remembered peripheral if possible, otherwise scan.
    func connect() {
        userInitiatedDisconnect = false
        lastFailure = nil
        start()
        beginConnectionAttempt()
    }

    /// Deliberate disconnect. No automatic rescan follows.
    func disconnect() {
        userInitiatedDisconnect = true
        cancelReconnectTimer()
        cancelScanTimeout()
        cancelConnectTimeout()
        cancelFallbackTimer()
        stopScanning()
        outgoing.removeAll()
        queuedCommandCount = 0

        if let peripheral {
            let wasConnected = peripheral.state == .connected
            central?.cancelPeripheralConnection(peripheral)
            // Cancelling a *pending* connection is not guaranteed to produce a
            // disconnect callback, so that case is torn down here instead.
            if !wasConnected {
                teardownConnectionState()
                setState(.disconnected)
            }
        } else {
            teardownConnectionState()
            setState(.disconnected)
        }
    }

    /// Drop the current link (if any) and immediately look for the arm again.
    func reconnect() {
        userInitiatedDisconnect = false
        lastFailure = nil

        guard let peripheral else {
            beginConnectionAttempt()
            return
        }

        let wasConnected = peripheral.state == .connected
        central?.cancelPeripheralConnection(peripheral)
        if wasConnected {
            // `didDisconnectPeripheral` restarts the search.
            return
        }
        teardownConnectionState()
        setState(.disconnected)
        beginConnectionAttempt()
    }

    // MARK: - Sending

    /// Queues a command. Movement commands replace any queued movement command
    /// so the arm always receives the newest target, never a stale backlog.
    func send(_ command: ArmCommand) {
        guard let central, central.state == .poweredOn else {
            if command.isMovement == false { lastFailure = .bluetoothOff }
            return
        }
        // Only queue while a connection actually exists or is being set up.
        guard peripheral != nil else { return }

        if command.isMovement, let index = outgoing.firstIndex(where: { $0.isMovement }) {
            outgoing[index] = command
        } else {
            if outgoing.count >= BLEManager.maximumQueuedCommands {
                // Shed the oldest movement command first; control commands stay.
                if let index = outgoing.firstIndex(where: { $0.isMovement }) {
                    outgoing.remove(at: index)
                } else {
                    outgoing.removeFirst()
                }
            }
            outgoing.append(command)
        }
        queuedCommandCount = outgoing.count
        drainQueue()
    }

    /// Emergency path: discards queued movement and puts STOP at the front.
    func sendEmergencyStop() {
        cancelQueuedMovementCommands()
        guard peripheral != nil, central?.state == .poweredOn else { return }
        outgoing.insert(.stop, at: 0)
        queuedCommandCount = outgoing.count
        drainQueue()
    }

    /// Removes movement commands that have not been written yet.
    func cancelQueuedMovementCommands() {
        outgoing.removeAll { $0.isMovement }
        queuedCommandCount = outgoing.count
    }

    private func drainQueue() {
        guard isReadyToSend,
              let peripheral,
              let rx = rxCharacteristic,
              peripheral.state == .connected else { return }

        let supportsWithoutResponse = rx.properties.contains(.writeWithoutResponse)
        let writeType: CBCharacteristicWriteType = supportsWithoutResponse ? .withoutResponse : .withResponse

        while !outgoing.isEmpty {
            if supportsWithoutResponse {
                // Respect flow control: the rest is written from
                // peripheralIsReady(toSendWriteWithoutResponse:).
                guard peripheral.canSendWriteWithoutResponse else { break }
            } else {
                // Acknowledged writes are strictly one at a time.
                guard !awaitingWriteResponse else { break }
                awaitingWriteResponse = true
            }

            let command = outgoing.removeFirst()
            peripheral.writeValue(command.data, for: rx, type: writeType)
            lastSentCommand = command.body
            noteWrite()
        }
        queuedCommandCount = outgoing.count
    }

    private func noteWrite() {
        let now = ProcessInfo.processInfo.systemUptime
        writeTimestamps.append(now)
        pruneWriteTimestamps(now: now)
        commandsPerSecond = Double(writeTimestamps.count)
    }

    private func pruneWriteTimestamps(now: TimeInterval) {
        writeTimestamps.removeAll { now - $0 > 1.0 }
    }

    // MARK: - Scanning and connecting

    private func beginConnectionAttempt() {
        guard let central else { return }
        guard central.state == .poweredOn else {
            reportRadioState(central.state)
            return
        }
        guard peripheral == nil else { return }   // never open a second connection
        cancelReconnectTimer()

        // 1. The peripheral used last time.
        if let stored = defaults.string(forKey: BLEManager.lastPeripheralKey),
           let uuid = UUID(uuidString: stored),
           let known = central.retrievePeripherals(withIdentifiers: [uuid]).first {
            attemptConnection(to: known)
            return
        }

        // 2. Already connected to the system by another app.
        if let existing = central.retrieveConnectedPeripherals(withServices: [BLEManager.serviceUUID]).first {
            attemptConnection(to: existing)
            return
        }

        // 3. Fresh scan.
        startScanning()
    }

    private func startScanning() {
        guard let central, central.state == .poweredOn else { return }
        guard peripheral == nil else { return }
        guard !central.isScanning else { return }   // never start a duplicate scan

        fallbackCandidate = nil
        setState(.scanning)
        central.scanForPeripherals(withServices: [BLEManager.serviceUUID],
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        startScanTimeout()
    }

    private func stopScanning() {
        cancelFallbackTimer()
        fallbackCandidate = nil
        guard let central, central.isScanning else { return }
        central.stopScan()
    }

    private func attemptConnection(to peripheral: CBPeripheral) {
        guard let central else { return }
        guard self.peripheral == nil else { return }

        cancelScanTimeout()
        stopScanning()

        self.peripheral = peripheral
        peripheral.delegate = self
        peripheralName = peripheral.name
        peripheralIdentifier = peripheral.identifier.uuidString

        setState(.connecting)
        central.connect(peripheral, options: nil)
        startConnectTimeout()
    }

    private func scheduleRescanAfterDisconnect() {
        guard !userInitiatedDisconnect else { return }
        guard reconnectTimer == nil else { return }   // exactly one reconnect timer

        let timer = Timer(timeInterval: BLEManager.rescanDelay, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.reconnectTimer = nil
            guard !self.userInitiatedDisconnect else { return }
            self.beginConnectionAttempt()
        }
        reconnectTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    // MARK: - Timers

    private func startScanTimeout() {
        cancelScanTimeout()
        let timer = Timer(timeInterval: BLEManager.scanTimeout, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.scanTimeoutTimer = nil
            guard self.peripheral == nil else { return }
            self.stopScanning()
            self.setState(.disconnected)
            self.lastFailure = .deviceNotFound
            Haptics.warning()
        }
        scanTimeoutTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func cancelScanTimeout() {
        scanTimeoutTimer?.invalidate()
        scanTimeoutTimer = nil
    }

    private func startConnectTimeout() {
        cancelConnectTimeout()
        let timer = Timer(timeInterval: BLEManager.connectTimeout, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.connectTimeoutTimer = nil
            guard let pending = self.peripheral, pending.state != .connected else { return }
            self.central?.cancelPeripheralConnection(pending)
            self.teardownConnectionState()
            self.setState(.disconnected)
            self.lastFailure = .connectionTimeout
            Haptics.warning()
        }
        connectTimeoutTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func cancelConnectTimeout() {
        connectTimeoutTimer?.invalidate()
        connectTimeoutTimer = nil
    }

    private func cancelReconnectTimer() {
        reconnectTimer?.invalidate()
        reconnectTimer = nil
    }

    private func cancelFallbackTimer() {
        fallbackTimer?.invalidate()
        fallbackTimer = nil
    }

    private func startRSSITimer() {
        stopRSSITimer()
        let timer = Timer(timeInterval: BLEManager.rssiInterval, repeats: true) { [weak self] _ in
            guard let self, let peripheral = self.peripheral, peripheral.state == .connected else { return }
            peripheral.readRSSI()
        }
        rssiTimer = timer
        RunLoop.main.add(timer, forMode: .common)
        peripheral?.readRSSI()
    }

    private func stopRSSITimer() {
        rssiTimer?.invalidate()
        rssiTimer = nil
    }

    private func startRateTimer() {
        guard rateTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            let now = ProcessInfo.processInfo.systemUptime
            self.pruneWriteTimestamps(now: now)
            let rate = Double(self.writeTimestamps.count)
            if self.commandsPerSecond != rate { self.commandsPerSecond = rate }
        }
        rateTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    // MARK: - Helpers

    private func setState(_ newState: BLEConnectionState) {
        guard state != newState else { return }
        state = newState
    }

    private func reportRadioState(_ radioState: CBManagerState) {
        switch radioState {
        case .poweredOff:
            setState(.poweredOff)
            lastFailure = .bluetoothOff
        case .unauthorized:
            setState(.unauthorized)
            lastFailure = .unauthorized
        case .unsupported:
            setState(.unsupported)
            lastFailure = .unsupported
        case .resetting, .unknown:
            setState(.unknown)
        case .poweredOn:
            break
        @unknown default:
            setState(.unknown)
        }
    }

    /// Clears everything tied to a live link. Safe to call repeatedly.
    private func teardownConnectionState() {
        cancelConnectTimeout()
        stopRSSITimer()
        peripheral?.delegate = nil
        peripheral = nil
        rxCharacteristic = nil
        txCharacteristic = nil
        isReadyToSend = false
        awaitingWriteResponse = false
        outgoing.removeAll()
        queuedCommandCount = 0
        assembler.reset()
        connectedSince = nil
        rssi = nil
        smoothedRSSI = nil
        signalQuality = .unknown
        commandsPerSecond = 0
        writeTimestamps.removeAll()
        IdleTimerCoordinator.shared.setConnected(false)
    }
}

// MARK: - CBCentralManagerDelegate

extension BLEManager: CBCentralManagerDelegate {

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            lastFailure = nil
            if state == .poweredOff || state == .unknown || state == .unauthorized || state == .unsupported {
                setState(.disconnected)
            }
            // Resume automatically after the radio comes back, unless the user
            // explicitly disconnected.
            if hasStarted && !userInitiatedDisconnect && peripheral == nil {
                beginConnectionAttempt()
            }
        default:
            stopScanning()
            cancelScanTimeout()
            cancelConnectTimeout()
            cancelReconnectTimer()
            teardownConnectionState()
            reportRadioState(central.state)
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        let advertisedName = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name

        if advertisedName == BLEManager.targetPeripheralName {
            self.rssi = RSSI.intValue
            attemptConnection(to: peripheral)
            return
        }

        // Not the expected name but it does advertise the UART service. Hold it
        // briefly in case the correctly named arm shows up a moment later.
        guard fallbackCandidate == nil else { return }
        fallbackCandidate = peripheral
        cancelFallbackTimer()
        let timer = Timer(timeInterval: BLEManager.namedDeviceGraceInterval, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.fallbackTimer = nil
            guard self.peripheral == nil, let candidate = self.fallbackCandidate else { return }
            self.attemptConnection(to: candidate)
        }
        fallbackTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        cancelConnectTimeout()
        guard peripheral === self.peripheral else {
            central.cancelPeripheralConnection(peripheral)
            return
        }

        peripheralName = peripheral.name ?? BLEManager.targetPeripheralName
        peripheralIdentifier = peripheral.identifier.uuidString
        defaults.set(peripheral.identifier.uuidString, forKey: BLEManager.lastPeripheralKey)

        connectedSince = Date()
        setState(.connected)
        assembler.reset()
        peripheral.discoverServices([BLEManager.serviceUUID])
    }

    func centralManager(_ central: CBCentralManager,
                        didFailToConnect peripheral: CBPeripheral,
                        error: Error?) {
        // Ignore late callbacks for a peripheral this manager has already let go.
        guard peripheral === self.peripheral else { return }
        teardownConnectionState()
        setState(.disconnected)
        lastFailure = .connectionFailed(error?.localizedDescription)
        Haptics.warning()
        scheduleRescanAfterDisconnect()
    }

    func centralManager(_ central: CBCentralManager,
                        didDisconnectPeripheral peripheral: CBPeripheral,
                        error: Error?) {
        // A late callback for a peripheral already released (for example after
        // an eager teardown) must not disturb a fresh connection attempt.
        guard peripheral === self.peripheral else { return }
        let wasIntentional = userInitiatedDisconnect
        teardownConnectionState()
        setState(.disconnected)

        if !wasIntentional {
            lastFailure = .unexpectedDisconnect(error?.localizedDescription)
            Haptics.warning()
            scheduleRescanAfterDisconnect()
        }
    }
}

// MARK: - CBPeripheralDelegate

extension BLEManager: CBPeripheralDelegate {

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error {
            lastFailure = .discoveryFailed(error.localizedDescription)
            central?.cancelPeripheralConnection(peripheral)
            return
        }
        guard let service = peripheral.services?.first(where: { $0.uuid == BLEManager.serviceUUID }) else {
            lastFailure = .serviceMissing
            central?.cancelPeripheralConnection(peripheral)
            return
        }
        peripheral.discoverCharacteristics([BLEManager.rxCharacteristicUUID,
                                            BLEManager.txCharacteristicUUID],
                                           for: service)
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didDiscoverCharacteristicsFor service: CBService,
                    error: Error?) {
        if let error {
            lastFailure = .discoveryFailed(error.localizedDescription)
            central?.cancelPeripheralConnection(peripheral)
            return
        }
        guard service.uuid == BLEManager.serviceUUID else { return }

        for characteristic in service.characteristics ?? [] {
            switch characteristic.uuid {
            case BLEManager.rxCharacteristicUUID:
                rxCharacteristic = characteristic
            case BLEManager.txCharacteristicUUID:
                txCharacteristic = characteristic
            default:
                break
            }
        }

        guard rxCharacteristic != nil, let tx = txCharacteristic else {
            lastFailure = .characteristicMissing
            central?.cancelPeripheralConnection(peripheral)
            return
        }

        peripheral.setNotifyValue(true, for: tx)
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didUpdateNotificationStateFor characteristic: CBCharacteristic,
                    error: Error?) {
        guard characteristic.uuid == BLEManager.txCharacteristicUUID else { return }

        if let error {
            lastFailure = BLEFailure(localizationKey: "error_notifications_failed",
                                     detail: error.localizedDescription)
            central?.cancelPeripheralConnection(peripheral)
            return
        }

        guard characteristic.isNotifying else { return }

        // The link is only considered usable once notifications are live.
        isReadyToSend = true
        lastFailure = nil
        startRSSITimer()
        IdleTimerCoordinator.shared.setConnected(true)
        Haptics.success()

        // Ask the arm where it is. Nothing is ever sent before this point, and
        // the app never sends HOME on its own.
        send(.get)
        drainQueue()
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didUpdateValueFor characteristic: CBCharacteristic,
                    error: Error?) {
        guard characteristic.uuid == BLEManager.txCharacteristicUUID else { return }
        if error != nil { return }
        guard let data = characteristic.value, !data.isEmpty else { return }

        for line in assembler.append(data) {
            guard let response = ArmResponse.parse(line) else { continue }
            lastReceivedLine = line
            responses.send(response)
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didWriteValueFor characteristic: CBCharacteristic,
                    error: Error?) {
        guard characteristic.uuid == BLEManager.rxCharacteristicUUID else { return }
        awaitingWriteResponse = false
        if let error {
            lastFailure = .writeFailed(error.localizedDescription)
        }
        drainQueue()
    }

    func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        drainQueue()
    }

    func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        guard error == nil else { return }
        let value = RSSI.intValue
        guard value != 127 else { return }   // 127 means "not available"
        rssi = value

        let smoothed: Double
        if let previous = smoothedRSSI {
            smoothed = previous + (Double(value) - previous) * 0.25
        } else {
            smoothed = Double(value)
        }
        smoothedRSSI = smoothed
        signalQuality = SignalQuality.from(rssi: smoothed)
    }

    func peripheral(_ peripheral: CBPeripheral, didModifyServices invalidatedServices: [CBService]) {
        guard invalidatedServices.contains(where: { $0.uuid == BLEManager.serviceUUID }) else { return }
        // The firmware restarted or changed its GATT table: rebuild from scratch.
        isReadyToSend = false
        rxCharacteristic = nil
        txCharacteristic = nil
        outgoing.removeAll()
        queuedCommandCount = 0
        assembler.reset()
        peripheral.discoverServices([BLEManager.serviceUUID])
    }
}
