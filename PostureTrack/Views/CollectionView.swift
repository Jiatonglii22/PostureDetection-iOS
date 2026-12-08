
import SwiftUI
import SwiftData

// MARK: - Sheet Presentation

private enum CollectionSheet: Identifiable {
    case posture
    case export

    var id: Self { self }
}

// MARK: - Collection View

struct CollectionView: View {

    @ObservedObject var bluetooth: BluetoothManager
    @ObservedObject var headphones: HeadphoneMotionManager
    @ObservedObject var recorder: RecordingManager

    @Query(sort: \Participant.participantID)
    private var participants: [Participant]

    @AppStorage("selectedParticipantID")
    private var selectedParticipantID = ""

    @State private var sessionID = "Session01"
    @State private var selectedPosture = "seated_upright"

    @State private var exportedTrial: ExportedTrial?
    @State private var exportMessage = ""

    @State private var activeSheet: CollectionSheet?

    // MARK: Posture Options

    private let postures = [
        "seated_upright",
        "seated_slouch",
        "seated_tech_neck",
        "seated_forward_lean",
        "seated_reclined",
        "seated_lean_left",
        "seated_lean_right",
        "seated_twist",
        "standing_upright",
        "standing_slouch",
        "standing_tech_neck",
        "sit_to_stand",
        "neck_side_to_side",
        "neck_up_down",
        "neck_roll"
    ]

    // MARK: Selected Participant

    private var selectedParticipant: Participant? {
        participants.first {
            $0.participantID == selectedParticipantID
        }
    }

    // MARK: Recording Availability

    private var canStartRecording: Bool {
        !recorder.isRecording &&
        selectedParticipant != nil &&
        !sessionID.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty &&
        bluetooth.isConnected &&
        headphones.isAvailable
    }

    // MARK: Time Formatting

    private func formattedElapsedTime(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let remainingSeconds = seconds % 60

        return String(
            format: "%02d:%02d",
            minutes,
            remainingSeconds
        )
    }

    // MARK: Posture Display Name

    private func formattedPosture(_ posture: String) -> String {
        posture
            .replacingOccurrences(of: "_", with: " ")
            .capitalized
    }

    // MARK: Body

    var body: some View {

        Form {

            // MARK: Participant

            Section("Participant") {

                if let participant = selectedParticipant {

                    Label {

                        VStack(alignment: .leading, spacing: 4) {

                            Text(participant.participantID)
                                .font(.headline)

                            Text(
                                "Height: \(participant.heightCm, specifier: "%.1f") cm · Weight: \(participant.weightKg, specifier: "%.1f") kg"
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }

                    } icon: {

                        Image(systemName: "person.crop.circle.fill")
                            .foregroundStyle(.green)
                    }

                    Text("To change participants, use the Profile tab.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                } else {

                    Label(
                        "No participant selected",
                        systemImage: "exclamationmark.circle"
                    )
                    .foregroundStyle(.red)

                    Text(
                        "Add and select a participant in the Profile tab before recording."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }

            // MARK: Trial Information

            Section("Trial Information") {

                TextField(
                    "Session ID (e.g. Session01)",
                    text: $sessionID
                )
                .autocorrectionDisabled()

                Button {
                    activeSheet = .posture
                } label: {

                    HStack {

                        Text("Posture")
                            .foregroundStyle(.primary)

                        Spacer()

                        Text(formattedPosture(selectedPosture))
                            .foregroundStyle(.secondary)

                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .disabled(recorder.isRecording)
            }

            // MARK: Sensor Status

            Section("Sensor Status") {

                Label(
                    bluetooth.isConnected
                        ? "XIAO connected"
                        : "XIAO disconnected",
                    systemImage: bluetooth.isConnected
                        ? "checkmark.circle.fill"
                        : "xmark.circle"
                )

                Label(
                    headphones.isAvailable
                        ? "Headphone motion available"
                        : "Headphone motion unavailable",
                    systemImage: headphones.isAvailable
                        ? "checkmark.circle.fill"
                        : "xmark.circle"
                )

                LabeledContent(
                    "Microcontroller samples",
                    value: "\(recorder.mcuSamples.count)"
                )

                LabeledContent(
                    "Headphone samples",
                    value: "\(recorder.headphoneSamples.count)"
                )
            }

            // MARK: Recording

            Section("Recording") {

                Text(recorder.status)
                    .foregroundStyle(.secondary)

                // Recording Timer / Elapsed Time

                if recorder.isRecording {

                    VStack(alignment: .leading, spacing: 10) {

                        if recorder.isContinuousRecording {

                            HStack {

                                Label(
                                    "Elapsed time",
                                    systemImage: "timer"
                                )

                                Spacer()

                                Text(
                                    formattedElapsedTime(
                                        recorder.elapsedSeconds
                                    )
                                )
                                .font(.title2)
                                .fontWeight(.bold)
                                .monospacedDigit()
                            }

                            Text(
                                "Continuous recording is active. It will continue until you manually stop it."
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        } else {

                            HStack {

                                Label(
                                    "Time remaining",
                                    systemImage: "timer"
                                )

                                Spacer()

                                Text("\(recorder.remainingSeconds) sec")
                                    .font(.title2)
                                    .fontWeight(.bold)
                                    .monospacedDigit()
                            }

                            ProgressView(
                                value: Double(
                                    60 - recorder.remainingSeconds
                                ),
                                total: 60
                            )

                            Text(
                                "Recording will stop automatically after 60 seconds."
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                }

                // Start 60-Second Recording

                Button {

                    guard let participant = selectedParticipant else {
                        return
                    }

                    exportedTrial = nil
                    exportMessage = ""

                    recorder.startRecording(
                        participantID: participant.participantID,
                        sessionID: sessionID,
                        posture: selectedPosture
                    )

                } label: {

                    Label(
                        "Start 60-Second Recording",
                        systemImage: "record.circle"
                    )
                }
                .disabled(!canStartRecording)

                // Start Continuous Recording

                Button {

                    guard let participant = selectedParticipant else {
                        return
                    }

                    exportedTrial = nil
                    exportMessage = ""

                    recorder.startContinuousRecording(
                        participantID: participant.participantID,
                        sessionID: sessionID,
                        posture: selectedPosture
                    )

                } label: {

                    Label(
                        "Start Continuous Recording",
                        systemImage: "infinity.circle"
                    )
                }
                .disabled(!canStartRecording)

                // Stop Recording

                Button(role: .destructive) {

                    recorder.stopRecording()

                } label: {

                    Label(
                        "Stop Recording",
                        systemImage: "stop.circle"
                    )
                }
                .disabled(!recorder.isRecording)
            }

            // MARK: Export

            Section("Save Trial") {

                Button("Export Current Trial") {
                    exportTrial()
                }
                .disabled(
                    recorder.isRecording ||
                    recorder.currentMetadata == nil ||
                    recorder.mcuSamples.isEmpty
                )

                if let participant = selectedParticipant {

                    NavigationLink {

                        RecordingHistoryView(
                            participantID: participant.participantID
                        )

                    } label: {

                        Label(
                            "Browse Saved Recordings",
                            systemImage: "folder"
                        )
                    }

                } else {

                    Text(
                        "Select a participant to browse saved recordings."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Button {

                    activeSheet = .export

                } label: {

                    Label(
                        "Export Session",
                        systemImage: "square.and.arrow.up"
                    )
                }
                .buttonStyle(.borderedProminent)
                .disabled(exportedTrial == nil)

                if !exportMessage.isEmpty {

                    Text(exportMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Individual CSV Sharing

                if let files = exportedTrial {

                    ShareLink(
                        item: files.microcontrollerURL
                    ) {

                        Label(
                            "Share Microcontroller CSV",
                            systemImage: "square.and.arrow.up"
                        )
                    }

                    ShareLink(
                        item: files.headphoneURL
                    ) {

                        Label(
                            "Share Headphone CSV",
                            systemImage: "square.and.arrow.up"
                        )
                    }

                    ShareLink(
                        item: files.metadataURL
                    ) {

                        Label(
                            "Share Trial Metadata",
                            systemImage: "square.and.arrow.up"
                        )
                    }
                }
            }
        }

        .navigationTitle("Data Collection")

        // MARK: Automatic Export After 60-Second Recording

        .onChange(of: recorder.recordingCompleted) { _, completed in

            guard completed else {
                return
            }

            exportTrial()
        }

        // MARK: Single Sheet Presentation

        .sheet(item: $activeSheet) { sheet in

            switch sheet {

            // MARK: Posture Selection Sheet

            case .posture:

                NavigationStack {

                    List {

                        ForEach(postures, id: \.self) { posture in

                            Button {

                                selectedPosture = posture
                                activeSheet = nil

                            } label: {

                                HStack {

                                    Text(formattedPosture(posture))
                                        .foregroundStyle(.primary)

                                    Spacer()

                                    if selectedPosture == posture {

                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.blue)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    .navigationTitle("Select Posture")
                    .navigationBarTitleDisplayMode(.inline)

                    .toolbar {

                        ToolbarItem(placement: .topBarTrailing) {

                            Button("Done") {
                                activeSheet = nil
                            }
                        }
                    }
                }
                .presentationDetents([.medium, .large])

            // MARK: Export Sheet

            case .export:

                if let trial = exportedTrial {

                    SessionShareSheet(
                        urls: [
                            trial.microcontrollerURL,
                            trial.headphoneURL,
                            trial.metadataURL
                        ]
                    )

                } else {

                    Text("No exported trial available.")
                }
            }
        }
    }

    // MARK: Export Function

    private func exportTrial() {

        guard let metadata = recorder.currentMetadata else {

            exportMessage = "No trial metadata available."
            return
        }

        guard !recorder.mcuSamples.isEmpty else {

            exportedTrial = nil
            exportMessage = "No microcontroller samples were collected."
            return
        }

        do {

            exportedTrial = try CSVExporter.export(
                metadata: metadata,
                mcuSamples: recorder.mcuSamples,
                headphoneSamples: recorder.headphoneSamples
            )

            if recorder.recordingCompleted {

                exportMessage =
                    "60-second trial completed and exported successfully."

            } else {

                exportMessage = "Trial exported successfully."
            }

        } catch {

            exportedTrial = nil

            exportMessage =
                "Export failed: \(error.localizedDescription)"
        }
    }
}

