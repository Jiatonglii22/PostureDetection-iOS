//
//  LiveMonitorView.swift
//  PostureTrack
//
//  Created by Jiatong Li on 11/20/26.
//


import SwiftUI

struct MonitorView: View {

    @ObservedObject var bluetooth: BluetoothManager
    @ObservedObject var headphones: HeadphoneMotionManager

    var body: some View {
        List {

            Section("Microcontroller") {

                statusRow(
                    "XIAO BLE",
                    bluetooth.isConnected ? "Connected" : "Disconnected"
                )

                statusRow(
                    "Received rows",
                    "\(bluetooth.sampleCount)"
                )

                if let s = bluetooth.latestSample {
                    Group {
                        statusRow("Upper accel X", s.axUpper)
                        statusRow("Upper accel Y", s.ayUpper)
                        statusRow("Upper accel Z", s.azUpper)

                        statusRow("Upper gyro X", s.gxUpper)
                        statusRow("Upper gyro Y", s.gyUpper)
                        statusRow("Upper gyro Z", s.gzUpper)

                        statusRow("Lower accel X", s.axLower)
                        statusRow("Lower accel Y", s.ayLower)
                        statusRow("Lower accel Z", s.azLower)

                        statusRow("Lower gyro X", s.gxLower)
                        statusRow("Lower gyro Y", s.gyLower)
                        statusRow("Lower gyro Z", s.gzLower)
                    }
                } else {
                    Text("Waiting for MPU measurements...")
                        .foregroundStyle(.secondary)
                }
            }

            Section("AirPods Pro 3") {

                Text(headphones.status)

                if let s = headphones.latestSample {
                    statusRow("Pitch (rad)", s.pitch)
                    statusRow("Roll (rad)", s.roll)
                    statusRow("Yaw (rad)", s.yaw)

                    statusRow("Rotation X", s.rotationX)
                    statusRow("Rotation Y", s.rotationY)
                    statusRow("Rotation Z", s.rotationZ)

                    statusRow("Gravity X", s.gravityX)
                    statusRow("Gravity Y", s.gravityY)
                    statusRow("Gravity Z", s.gravityZ)

                    statusRow("User accel X", s.userAccX)
                    statusRow("User accel Y", s.userAccY)
                    statusRow("User accel Z", s.userAccZ)
                } else {
                    Text("Waiting for headphone measurements...")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Live Monitor")
    }

    private func statusRow(
        _ title: String,
        _ value: String
    ) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    private func statusRow(
        _ title: String,
        _ value: Double
    ) -> some View {
        statusRow(title, String(format: "%.4f", value))
    }
}
