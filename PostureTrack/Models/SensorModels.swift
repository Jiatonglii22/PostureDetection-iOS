//
//  SensorModels.swift
//  PostureTrack
//
//  Created by Jiatong Li on 11/20/26.
//


import Foundation

struct MCUSample: Identifiable {
    let id = UUID()

    // Original XIAO clock
    let timestampMs: Double

    // Converted to the shared iPhone recording timeline
    var synchronizedTimestampMs: Double? = nil

    let axUpper: Double
    let ayUpper: Double
    let azUpper: Double
    let gxUpper: Double
    let gyUpper: Double
    let gzUpper: Double

    let axLower: Double
    let ayLower: Double
    let azLower: Double
    let gxLower: Double
    let gyLower: Double
    let gzLower: Double

    let phoneReceiveTime: Double
}

struct HeadphoneSample: Identifiable {
    let id = UUID()

    let motionTimestamp: Double
    let phoneReceiveTime: Double

    let pitch: Double
    let roll: Double
    let yaw: Double

    let rotationX: Double
    let rotationY: Double
    let rotationZ: Double

    let gravityX: Double
    let gravityY: Double
    let gravityZ: Double

    let userAccX: Double
    let userAccY: Double
    let userAccZ: Double
}

struct TrialMetadata {
    let participantID: String
    let sessionID: String
    let posture: String
    let startDate: Date

    // iPhone monotonic clock at recording start
    let recordingStartUptime: Double

    // Estimated relationship:
    // iPhone uptime (ms) = XIAO millis() + offset
    let mcuClockOffsetMs: Double
    let syncRoundTripMs: Double
}
