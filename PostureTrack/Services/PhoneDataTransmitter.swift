
import Foundation
import Combine

@MainActor
final class PhoneDataTransmitter: ObservableObject {

    // MARK: - Published State

    @Published var isConnected = false
    @Published var status = "Disconnected"

    // MARK: - WebSocket

    private var webSocketTask: URLSessionWebSocketTask?
    private let session = URLSession(configuration: .default)

    private let serverURL = URL(
        string: "ws://IP-Address/sensor" // REPLACE with Actual IP Address
    )!

    private var isConnecting = false
    private var connectionCompletions: [(Bool) -> Void] = []

    // MARK: - Connect

    func connect(completion: ((Bool) -> Void)? = nil) {

        if isConnected {
            completion?(true)
            return
        }

        if let completion {
            connectionCompletions.append(completion)
        }

        guard !isConnecting else {
            return
        }

        isConnecting = true
        status = "Connecting to laptop..."

        let task = session.webSocketTask(with: serverURL)
        webSocketTask = task

        task.resume()

        task.sendPing { [weak self] error in

            Task { @MainActor in

                guard let self else { return }

                self.isConnecting = false

                if let error {

                    print("WebSocket connection failed:", error)

                    task.cancel(
                        with: .goingAway,
                        reason: nil
                    )

                    self.webSocketTask = nil
                    self.isConnected = false
                    self.status = "Connection failed: \(error.localizedDescription)"

                    self.finishConnection(success: false)
                    return
                }

                self.isConnected = true
                self.status = "Connected to laptop"

                print("WebSocket connected to laptop")

                self.finishConnection(success: true)
                self.receiveMessages()
            }
        }
    }

    private func finishConnection(success: Bool) {

        let callbacks = connectionCompletions
        connectionCompletions.removeAll()

        for callback in callbacks {
            callback(success)
        }
    }

    // MARK: - Disconnect

    func disconnect() {

        webSocketTask?.cancel(
            with: .normalClosure,
            reason: nil
        )

        webSocketTask = nil
        isConnected = false
        isConnecting = false
        status = "Disconnected"

        finishConnection(success: false)
    }

    // MARK: - Send Sensor Data

    func sendBrace(
        timeMs: Double,
        sample: [String: Double]
    ) {
        send(
            type: "brace",
            timeMs: timeMs,
            sample: sample
        )
    }

    func sendHeadphone(
        timeMs: Double,
        sample: [String: Double]
    ) {
        send(
            type: "headphone",
            timeMs: timeMs,
            sample: sample
        )
    }

    private func send(
        type: String,
        timeMs: Double,
        sample: [String: Double]
    ) {

        guard let task = webSocketTask,
              isConnected else {
            return
        }

        let message: [String: Any] = [
            "type": type,
            "time_ms": timeMs,
            "sample": sample
        ]

        guard
            let data = try? JSONSerialization.data(
                withJSONObject: message
            ),
            let text = String(
                data: data,
                encoding: .utf8
            )
        else {
            print("Could not encode sensor message")
            return
        }

        task.send(.string(text)) { [weak self] error in

            guard let error else { return }

            Task { @MainActor in

                guard let self else { return }

                print("WebSocket send error:", error)

                self.isConnected = false
                self.status = "Connection lost"

                self.webSocketTask?.cancel(
                    with: .goingAway,
                    reason: nil
                )

                self.webSocketTask = nil
            }
        }
    }

    // MARK: - Receive Server Messages

    private func receiveMessages() {

        guard let task = webSocketTask else {
            return
        }

        task.receive { [weak self] result in

            Task { @MainActor in

                guard let self else { return }

                switch result {

                case .success:
                    self.receiveMessages()

                case .failure(let error):

                    print("WebSocket receive error:", error)

                    self.isConnected = false
                    self.status = "Connection lost"
                    self.webSocketTask = nil
                }
            }
        }
    }
}

