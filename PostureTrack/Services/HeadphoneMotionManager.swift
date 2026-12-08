//
//  HeadphoneMotionManager.swift
//  PostureTrack
//
//  Created by Jiatong Li on 11/20/26.
//



import Foundation
import CoreMotion
import Combine

final class HeadphoneMotionManager: ObservableObject {

    private let motionManager = CMHeadphoneMotionManager()

    @Published var isAvailable = false
    @Published var isStreaming = false
    @Published var status = "Headphone motion not checked"
    @Published var latestSample: HeadphoneSample?
    @Published private(set) var sampleCount = 0

    var onSample: ((HeadphoneSample) -> Void)?

    func checkAvailability() {
        isAvailable = motionManager.isDeviceMotionAvailable

        status = isAvailable
            ? "Headphone motion available"
            : "Headphone motion unavailable"

        print("Headphone motion available: \(isAvailable)")
        print("Headphone authorization: \(CMHeadphoneMotionManager.authorizationStatus())")
    }

    @discardableResult
    func startUpdates() -> Bool {
        checkAvailability()

        guard isAvailable else {
            status = "Headphone motion unavailable"
            return false
        }

        guard !isStreaming else {
            return true
        }

        sampleCount = 0
        status = "Starting headphone motion..."

        print("Starting CMHeadphoneMotionManager...")
        print("Authorization: \(CMHeadphoneMotionManager.authorizationStatus())")

        motionManager.startDeviceMotionUpdates(
            to: OperationQueue.main
        ) { [weak self] motion, error in

            guard let self = self else { return }

            print("HEADPHONE CALLBACK INVOKED")

            if let error = error {
                self.status = "Motion error: \(error.localizedDescription)"
                self.isStreaming = false
                print("HEADPHONE ERROR: \(error)")
                return
            }

            guard let motion = motion else {
                print("Motion callback returned nil")
                return
            }

            let attitude = motion.attitude
            let rotation = motion.rotationRate
            let gravity = motion.gravity
            let acceleration = motion.userAcceleration

            let sample = HeadphoneSample(
                motionTimestamp: motion.timestamp,
                phoneReceiveTime: ProcessInfo.processInfo.systemUptime,
                pitch: attitude.pitch,
                roll: attitude.roll,
                yaw: attitude.yaw,
                rotationX: rotation.x,
                rotationY: rotation.y,
                rotationZ: rotation.z,
                gravityX: gravity.x,
                gravityY: gravity.y,
                gravityZ: gravity.z,
                userAccX: acceleration.x,
                userAccY: acceleration.y,
                userAccZ: acceleration.z
            )

            self.latestSample = sample
            self.sampleCount += 1
            self.isStreaming = true
            self.status = "Receiving headphone motion"

            self.onSample?(sample)

            if self.sampleCount == 1 {
                print("FIRST HEADPHONE SAMPLE RECEIVED")
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard let self = self else { return }

            if self.sampleCount == 0 && self.status == "Starting headphone motion..." {
                self.status = "No headphone samples received after 5 seconds"
                print("WARNING: No headphone motion samples received after 5 seconds")
            }
        }

        return true
    }
    func stopUpdates() {
        motionManager.stopDeviceMotionUpdates()
        isStreaming = false
        status = "Headphone motion stopped"

        print("Headphone motion stopped. Total samples: \(sampleCount)")
    }
}
