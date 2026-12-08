
import Foundation
import Combine

final class RecordingManager: ObservableObject {

    // MARK: - Dependencies

    private let bluetooth: BluetoothManager
    private let headphones: HeadphoneMotionManager
    private let transmitter: PhoneDataTransmitter

    // MARK: - Recording Configuration

    private let recordingDuration: TimeInterval = 60

    private var recordingStartUptime: Double = 0
    private var recordingTimer: Timer?
    private var recordingEndUptime: Double = 0

    // MARK: - Published Properties

    @Published var isRecording = false
    @Published var isContinuousRecording = false

    @Published var status = "Ready"

    @Published var mcuSamples: [MCUSample] = []
    @Published var headphoneSamples: [HeadphoneSample] = []

    @Published var currentMetadata: TrialMetadata?

    @Published var remainingSeconds = 60
    @Published var elapsedSeconds = 0

    @Published var recordingCompleted = false

    // MARK: - Initialization

    init(
        bluetooth: BluetoothManager,
        headphones: HeadphoneMotionManager,
        transmitter: PhoneDataTransmitter
    ) {
        self.bluetooth = bluetooth
        self.headphones = headphones
        self.transmitter = transmitter
    }

    deinit {
        recordingTimer?.invalidate()
    }

    // MARK: - Standard Recording

    func startRecording(
        participantID: String,
        sessionID: String,
        posture: String
    ) {
        prepareRecording(
            participantID: participantID,
            sessionID: sessionID,
            posture: posture,
            continuous: false
        )
    }

    // MARK: - Continuous Recording

    func startContinuousRecording(
        participantID: String,
        sessionID: String,
        posture: String
    ) {
        prepareRecording(
            participantID: participantID,
            sessionID: sessionID,
            posture: posture,
            continuous: true
        )
    }

    // MARK: - Prepare Recording

    
    private func prepareRecording(
        participantID: String,
        sessionID: String,
        posture: String,
        continuous: Bool
    ) {

        guard !isRecording else { return }

        guard bluetooth.isConnected else {
            status = "Connect the microcontroller first"
            return
        }

        let cleanParticipantID =
            participantID.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        let cleanSessionID =
            sessionID.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        guard !cleanParticipantID.isEmpty else {
            status = "Select a participant first"
            return
        }

        guard !cleanSessionID.isEmpty else {
            status = "Enter a session ID"
            return
        }

        // Reset previous recording data.
        mcuSamples.removeAll()
        headphoneSamples.removeAll()
        currentMetadata = nil

        recordingCompleted = false
        remainingSeconds = 60
        elapsedSeconds = 0

        isContinuousRecording = continuous

        status = "Synchronizing sensor clocks..."

        // Step 1: Synchronize XIAO clock with iPhone uptime.
        bluetooth.synchronize { [weak self] success in

            guard let self else { return }

            guard success else {
                self.status = "Synchronization failed. Try again."
                return
            }

            guard self.headphones.isAvailable else {
                self.status = "Headphone motion is unavailable"
                return
            }

            // Step 2: Establish WebSocket connection.
            self.status = "Connecting to laptop..."

            Task { @MainActor in

                self.transmitter.connect { [weak self] connected in

                    guard let self else { return }

                    guard connected else {
                        self.status =
                            "Laptop connection failed: \(self.transmitter.status)"
                        print("Recording not started: WebSocket unavailable")
                        return
                    }

                    print("Laptop connection confirmed. Starting recording.")

                    // Step 3: Start recording only after connection succeeds.
                    self.beginRecording(
                        participantID: cleanParticipantID,
                        sessionID: cleanSessionID,
                        posture: posture,
                        continuous: continuous
                    )
                }
            }
        }
    }


    // MARK: - Begin Recording

    private func beginRecording(
        participantID: String,
        sessionID: String,
        posture: String,
        continuous: Bool
    ) {

        // Shared iPhone uptime reference for both sensor streams.

        recordingStartUptime =
            ProcessInfo.processInfo.systemUptime

        let startDate = Date()

        currentMetadata = TrialMetadata(
            participantID: participantID,
            sessionID: sessionID,
            posture: posture,
            startDate: startDate,
            recordingStartUptime: recordingStartUptime,
            mcuClockOffsetMs: bluetooth.mcuClockOffsetMs,
            syncRoundTripMs: bluetooth.syncRoundTripMs
        )

        // MARK: XIAO / MCU Callback

        bluetooth.onSample = { [weak self] sample in

            guard let self = self,
                  self.isRecording else {
                return
            }

            var synchronizedSample = sample

            let phoneUptimeMs =
                self.bluetooth.convertMCUTimestampToPhoneUptimeMs(
                    sample.timestampMs
                )

            let elapsedMs =
                phoneUptimeMs -
                self.recordingStartUptime * 1000.0

            guard elapsedMs >= 0 else { return }

            synchronizedSample.synchronizedTimestampMs = elapsedMs

            // Preserve local recording data.

            self.mcuSamples.append(synchronizedSample)

            // Stream XIAO data to laptop.

            self.transmitter.sendBrace(
                timeMs: elapsedMs,
                sample: [
                    "upper_ax": sample.axUpper,
                    "upper_ay": sample.ayUpper,
                    "upper_az": sample.azUpper,
                    "upper_gx": sample.gxUpper,
                    "upper_gy": sample.gyUpper,
                    "upper_gz": sample.gzUpper,
                    "lower_ax": sample.axLower,
                    "lower_ay": sample.ayLower,
                    "lower_az": sample.azLower,
                    "lower_gx": sample.gxLower,
                    "lower_gy": sample.gyLower,
                    "lower_gz": sample.gzLower
                ]
            )
        }

        // MARK: AirPods Callback

        headphones.onSample = { [weak self] sample in

            guard let self = self,
                  self.isRecording else {
                return
            }

            let elapsedMs =
                (sample.motionTimestamp -
                 self.recordingStartUptime) * 1000.0

            guard elapsedMs >= 0 else { return }

            // Preserve local recording data.

            self.headphoneSamples.append(sample)

            // Stream AirPods data to laptop.

            self.transmitter.sendHeadphone(
                timeMs: elapsedMs,
                sample: [
                    "pitch": sample.pitch,
                    "roll": sample.roll,
                    "yaw": sample.yaw,
                    "rotation_x": sample.rotationX,
                    "rotation_y": sample.rotationY,
                    "rotation_z": sample.rotationZ,
                    "gravity_x": sample.gravityX,
                    "gravity_y": sample.gravityY,
                    "gravity_z": sample.gravityZ,
                    "user_acc_x": sample.userAccX,
                    "user_acc_y": sample.userAccY,
                    "user_acc_z": sample.userAccZ
                ]
            )
        }

        // MARK: Start Sensor Collection

        isRecording = true

        status = "Starting sensor collection..."

        guard headphones.startUpdates() else {

            isRecording = false

            bluetooth.onSample = nil
            headphones.onSample = nil

            currentMetadata = nil

            status = "Headphone motion is unavailable"

            return
        }

        // Select recording timer.

        if continuous {
            startElapsedTimer()
            status = "Continuous recording in progress"
        } else {
            startCountdown()
            status = "Recording both synchronized sensor streams"
        }
    }

    // MARK: - Standard 60-Second Countdown

    private func startCountdown() {

        recordingTimer?.invalidate()

        recordingEndUptime =
            ProcessInfo.processInfo.systemUptime +
            recordingDuration

        remainingSeconds = 60

        recordingTimer = Timer.scheduledTimer(
            withTimeInterval: 0.2,
            repeats: true
        ) { [weak self] timer in

            guard let self = self,
                  self.isRecording else {
                timer.invalidate()
                return
            }

            let currentUptime =
                ProcessInfo.processInfo.systemUptime

            let timeLeft =
                self.recordingEndUptime - currentUptime

            if timeLeft <= 0 {

                self.remainingSeconds = 0

                timer.invalidate()

                self.finishRecording(automatically: true)

            } else {

                self.remainingSeconds = Int(ceil(timeLeft))
            }
        }
    }

    // MARK: - Continuous Elapsed Timer

    private func startElapsedTimer() {

        recordingTimer?.invalidate()

        elapsedSeconds = 0

        recordingTimer = Timer.scheduledTimer(
            withTimeInterval: 1.0,
            repeats: true
        ) { [weak self] timer in

            guard let self = self,
                  self.isRecording else {
                timer.invalidate()
                return
            }

            let elapsed =
                ProcessInfo.processInfo.systemUptime -
                self.recordingStartUptime

            self.elapsedSeconds = Int(elapsed)
        }
    }

    // MARK: - Stop Recording

    func stopRecording() {

        guard isRecording else { return }

        finishRecording(automatically: false)
    }

    // MARK: - Finish Recording

    private func finishRecording(automatically: Bool) {

        guard isRecording else { return }

        recordingTimer?.invalidate()
        recordingTimer = nil

        isRecording = false

        // Stop receiving sensor callbacks.

        bluetooth.onSample = nil
        headphones.onSample = nil

        headphones.stopUpdates()

        if automatically {

            remainingSeconds = 0
            recordingCompleted = true

            status = "60-second recording complete. Exporting trial..."

        } else if isContinuousRecording {

            status = "Continuous recording stopped manually. Ready to export."

        } else {

            status = "Recording stopped manually"
        }
    }
}

