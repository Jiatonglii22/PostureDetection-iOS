//
//  DeviceView.swift
//  PostureTrack
//
//  Created by Jiatong Li on 11/20/26.
//


import SwiftUI

struct DeviceView: View {

    @ObservedObject var bluetooth: BluetoothManager
    @ObservedObject var headphones: HeadphoneMotionManager

    var body: some View {

        List {

            // MARK: - XIAO
            Section("Microcontroller — XIAO") {

                HStack {
                    Text("Connection")
                    Spacer()
                    Text(bluetooth.status)
                        .foregroundStyle(
                            bluetooth.isConnected ? .green : .secondary
                        )
                }

                HStack {
                    Text("Received samples")
                    Spacer()
                    Text("\(bluetooth.sampleCount)")
                        .monospacedDigit()
                        .fontWeight(.semibold)
                }

                Button("Scan for PostureTrack") {
                    bluetooth.startScanning()
                }
                .disabled(bluetooth.isConnected)

                Button("Disconnect XIAO", role: .destructive) {
                    bluetooth.disconnect()
                }
                .disabled(!bluetooth.isConnected)
            }

            // MARK: - AirPods
            Section("AirPods Pro 3") {

                HStack {
                    Text("Motion availability")
                    Spacer()
                    Text(headphones.isAvailable ? "Available" : "Unavailable")
                        .foregroundStyle(
                            headphones.isAvailable ? .green : .secondary
                        )
                }

                HStack {
                    Text("Motion status")
                    Spacer()
                    Text(headphones.status)
                        .foregroundStyle(
                            headphones.isStreaming ? .green : .secondary
                        )
                        .multilineTextAlignment(.trailing)
                }

                HStack {
                    Text("Headphone samples")
                    Spacer()
                    Text("\(headphones.sampleCount)")
                        .monospacedDigit()
                        .fontWeight(.semibold)
                        .foregroundStyle(
                            headphones.sampleCount > 0 ? .green : .primary
                        )
                }

                if let sample = headphones.latestSample {
                    Divider()

                    Text("Latest Motion Values")
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    LabeledContent(
                        "Pitch",
                        value: String(format: "%.3f", sample.pitch)
                    )

                    LabeledContent(
                        "Roll",
                        value: String(format: "%.3f", sample.roll)
                    )

                    LabeledContent(
                        "Yaw",
                        value: String(format: "%.3f", sample.yaw)
                    )
                }

                Button("Check Headphone Motion") {
                    headphones.checkAvailability()
                }

                Button("Start Motion Test") {
                    headphones.startUpdates()
                }
                .disabled(!headphones.isAvailable || headphones.isStreaming)

                Button("Stop Motion Test", role: .destructive) {
                    headphones.stopUpdates()
                }
                .disabled(!headphones.isStreaming)
            }

            // MARK: - Requirements
            Section("Connection Requirements") {

                Text("Connect your AirPods to the iPhone through Bluetooth settings.")

                Text("Wear your AirPods during the motion test.")

                Text("Connect the XIAO using the PostureTrack BLE service.")

                Text("Headphone motion testing can run independently of recording.")
            }
        }
        .navigationTitle("Devices")
    }
}
