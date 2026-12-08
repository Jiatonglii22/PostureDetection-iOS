//
//  CSVExporter.swift
//  PostureTrack
//
//  Created by Jiatong Li on 11/20/26.
//


import Foundation

struct ExportedTrial {
    let microcontrollerURL: URL
    let headphoneURL: URL
    let metadataURL: URL
}

enum CSVExporter {

    static func export(
        metadata: TrialMetadata,
        mcuSamples: [MCUSample],
        headphoneSamples: [HeadphoneSample]
    ) throws -> ExportedTrial {

        let fileManager = FileManager.default

        let documents = fileManager.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]

        let participantID = safeFolderName(metadata.participantID)
        let sessionID = safeFolderName(metadata.sessionID)
        let posture = safeFolderName(metadata.posture)

        let participantFolder = documents
            .appendingPathComponent("Participants", isDirectory: true)
            .appendingPathComponent(participantID, isDirectory: true)

        let sessionFolder = participantFolder
            .appendingPathComponent(sessionID, isDirectory: true)

        let trialFolderName = [
            participantID,
            sessionID,
            posture,
            ISO8601DateFormatter().string(from: metadata.startDate)
                .replacingOccurrences(of: ":", with: "-")
        ].joined(separator: "_")

        let trialFolder = sessionFolder
            .appendingPathComponent(trialFolderName, isDirectory: true)

        try fileManager.createDirectory(
            at: trialFolder,
            withIntermediateDirectories: true
        )

        let baseName = "\(participantID)_\(sessionID)_\(posture)"

        let mcuURL = trialFolder.appendingPathComponent(
            "\(baseName).csv"
        )

        let headphoneURL = trialFolder.appendingPathComponent(
            "\(baseName)_headphone.csv"
        )

        let metadataURL = trialFolder.appendingPathComponent(
            "\(baseName)_metadata.csv"
        )

        // MARK: - Microcontroller CSV

        var mcuCSV = """
        timestamp_ms,mcu_timestamp_ms,phone_receive_time_s,ax_upper,ay_upper,az_upper,gx_upper,gy_upper,gz_upper,ax_lower,ay_lower,az_lower,gx_lower,gy_lower,gz_lower
        """

        for sample in mcuSamples {

            let row = [
                sample.synchronizedTimestampMs ?? Double.nan,
                sample.timestampMs,
                sample.phoneReceiveTime,
                sample.axUpper,
                sample.ayUpper,
                sample.azUpper,
                sample.gxUpper,
                sample.gyUpper,
                sample.gzUpper,
                sample.axLower,
                sample.ayLower,
                sample.azLower,
                sample.gxLower,
                sample.gyLower,
                sample.gzLower
            ]
            .map { String($0) }
            .joined(separator: ",")

            mcuCSV += "\n" + row
        }

        // MARK: - Headphone CSV

        var headphoneCSV = """
        timestamp_ms,motion_timestamp_s,phone_receive_time_s,pitch_rad,roll_rad,yaw_rad,rotation_x,rotation_y,rotation_z,gravity_x,gravity_y,gravity_z,user_acc_x,user_acc_y,user_acc_z
        """

        for sample in headphoneSamples {

            // CoreMotion timestamps are expected to use the
            // iPhone's monotonic seconds-since-boot clock.
            let commonTimestampMs =
                (sample.motionTimestamp - metadata.recordingStartUptime)
                * 1000.0

            let row = [
                commonTimestampMs,
                sample.motionTimestamp,
                sample.phoneReceiveTime,
                sample.pitch,
                sample.roll,
                sample.yaw,
                sample.rotationX,
                sample.rotationY,
                sample.rotationZ,
                sample.gravityX,
                sample.gravityY,
                sample.gravityZ,
                sample.userAccX,
                sample.userAccY,
                sample.userAccZ
            ]
            .map { String($0) }
            .joined(separator: ",")

            headphoneCSV += "\n" + row
        }

        // MARK: - Metadata CSV

        let dateFormatter = ISO8601DateFormatter()

        let metadataCSV = [
            [
                "participant_id",
                "session_id",
                "posture",
                "start_date",
                "recording_start_uptime_s",
                "mcu_clock_offset_ms",
                "sync_adjusted_round_trip_ms",
                "sync_exchange_count",
                "mcu_sample_count",
                "headphone_sample_count"
            ].joined(separator: ","),

            [
                csvField(metadata.participantID),
                csvField(metadata.sessionID),
                csvField(metadata.posture),
                csvField(dateFormatter.string(from: metadata.startDate)),
                String(metadata.recordingStartUptime),
                String(metadata.mcuClockOffsetMs),
                String(metadata.syncRoundTripMs),
                "8",
                String(mcuSamples.count),
                String(headphoneSamples.count)
            ].joined(separator: ",")
        ].joined(separator: "\n")

        // MARK: - Write files

        try mcuCSV.write(
            to: mcuURL,
            atomically: true,
            encoding: .utf8
        )

        try headphoneCSV.write(
            to: headphoneURL,
            atomically: true,
            encoding: .utf8
        )

        try metadataCSV.write(
            to: metadataURL,
            atomically: true,
            encoding: .utf8
        )

        return ExportedTrial(
            microcontrollerURL: mcuURL,
            headphoneURL: headphoneURL,
            metadataURL: metadataURL
        )
    }

    // MARK: - Helpers

    private static func safeFolderName(_ value: String) -> String {

        let allowedCharacters = CharacterSet.alphanumerics
            .union(CharacterSet(charactersIn: "_-"))

        let result = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .unicodeScalars
            .map {
                allowedCharacters.contains($0) ? String($0) : "_"
            }
            .joined()

        return result.isEmpty ? "Unknown" : result
    }

    private static func csvField(_ value: String) -> String {

        let escaped = value.replacingOccurrences(
            of: "\"",
            with: "\"\""
        )

        return "\"\(escaped)\""
    }
}
