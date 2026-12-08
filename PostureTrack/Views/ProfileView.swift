
import SwiftUI
import SwiftData

private enum ParticipantSheet: Identifiable {
    case add
    case edit(Participant)

    var id: String {
        switch self {
        case .add:
            return "add"
        case .edit(let participant):
            return "edit-\(participant.participantID)"
        }
    }
}

struct ProfileView: View {

    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Participant.participantID)
    private var participants: [Participant]

    @AppStorage("selectedParticipantID")
    private var selectedParticipantID = ""

    // Legacy profile values from the previous version
    @AppStorage("participantID")
    private var legacyParticipantID = ""

    @AppStorage("profileHeightCm")
    private var legacyHeightCm = ""

    @AppStorage("profileWeightKg")
    private var legacyWeightKg = ""

    @State private var activeSheet: ParticipantSheet?

    @State private var showDeleteAlert = false
    @State private var participantToDelete: Participant?
    @State private var deleteError: String?

    @State private var participantArchiveURL: URL?
    @State private var isExportingParticipant = false
    @State private var participantExportError: String?

    var body: some View {

        List {

            // MARK: - Introduction

            Section {
                VStack(alignment: .leading, spacing: 6) {

                    Text("Participant Management")
                        .font(.title2)
                        .fontWeight(.bold)

                    Text("Add and manage participants for your posture data collection study.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            }

            // MARK: - Participants

            Section {

                if participants.isEmpty {

                    ContentUnavailableView(
                        "No Participants",
                        systemImage: "person.crop.circle.badge.plus",
                        description: Text(
                            "Add a participant to begin collecting data."
                        )
                    )

                } else {

                    ForEach(participants) { participant in

                        HStack(spacing: 12) {

                            Button {
                                selectedParticipantID =
                                    participant.participantID
                            } label: {

                                HStack {

                                    VStack(
                                        alignment: .leading,
                                        spacing: 5
                                    ) {

                                        Text(participant.participantID)
                                            .font(.headline)
                                            .foregroundStyle(.primary)

                                        Text(
                                            "Height: \(participant.heightCm, specifier: "%.1f") cm  ·  Weight: \(participant.weightKg, specifier: "%.1f") kg"
                                        )
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    if selectedParticipantID ==
                                        participant.participantID {

                                        Label(
                                            "Selected",
                                            systemImage: "checkmark.circle.fill"
                                        )
                                        .font(.caption)
                                        .foregroundStyle(.green)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                activeSheet = .edit(participant)
                            } label: {

                                Image(systemName: "pencil")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(
                                "Edit \(participant.participantID)"
                            )
                        }
                        .padding(.vertical, 4)
                    }
                    .onDelete(perform: deleteParticipants)
                }

            } header: {

                HStack {

                    Text("Participants")

                    Spacer()

                    Text("\(participants.count) total")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            // MARK: - Add Participant

            Section {

                Button {
                    activeSheet = .add
                } label: {

                    Label(
                        "Add New Participant",
                        systemImage: "plus.circle.fill"
                    )
                }
            }

            // MARK: - Current Selection

            if !selectedParticipantID.isEmpty {

                Section("Current Selection") {

                    LabeledContent(
                        "Active Participant",
                        value: selectedParticipantID
                    )

                    Text("New recordings will use this participant.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // MARK: - Participant Data Export

                Section("Participant Data Export") {

                    Text(
                        "Export all recorded sessions and posture trials for \(selectedParticipantID)."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    Button {

                        exportAllParticipantRecordings()

                    } label: {

                        HStack {

                            if isExportingParticipant {
                                ProgressView()
                            } else {
                                Image(systemName: "archivebox")
                            }

                            Text(
                                isExportingParticipant
                                ? "Preparing Archive..."
                                : "Export All Recordings"
                            )
                        }
                    }
                    .disabled(isExportingParticipant)

                    if let archiveURL = participantArchiveURL {

                        ShareLink(item: archiveURL) {

                            Label(
                                "Share ZIP File",
                                systemImage: "square.and.arrow.up"
                            )
                        }

                        Text(archiveURL.lastPathComponent)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if let error = participantExportError {

                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }

            // MARK: - Deletion Error

            if let deleteError = deleteError {

                Section("Deletion Status") {

                    Text(deleteError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("Participants")

        // MARK: - Toolbar

        .toolbar {

            ToolbarItem(placement: .topBarTrailing) {
                EditButton()
            }
        }

        // MARK: - Participant Sheets

        .sheet(item: $activeSheet) { sheet in

            switch sheet {

            case .add:

                NavigationStack {
                    ParticipantEditorView(participant: nil)
                }

            case .edit(let participant):

                NavigationStack {
                    ParticipantEditorView(participant: participant)
                }
            }
        }

        // MARK: - Delete Confirmation

        .alert(
            "Delete Participant?",
            isPresented: $showDeleteAlert
        ) {

            Button("Cancel", role: .cancel) {
                participantToDelete = nil
            }

            Button("Delete", role: .destructive) {
                confirmDelete()
            }

        } message: {

            Text("""
            This will permanently delete the participant's profile and all recordings stored on this device, including XIAO data, AirPods data, metadata, and session folders.

            Previously exported or shared copies will not be deleted. This action cannot be undone.
            """)
        }

        // MARK: - Initial Setup

        .onAppear {

            migrateLegacyProfile()
            validateSelectedParticipant()
        }

        .onChange(of: participants.count) { _, _ in

            validateSelectedParticipant()
        }
    }

    // MARK: - Legacy Migration

    private func migrateLegacyProfile() {

        guard participants.isEmpty else { return }

        let oldID = legacyParticipantID
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()

        guard
            !oldID.isEmpty,
            let height = Double(legacyHeightCm),
            let weight = Double(legacyWeightKg)
        else {
            return
        }

        let participant = Participant(
            participantID: oldID,
            heightCm: height,
            weightKg: weight
        )

        modelContext.insert(participant)
        selectedParticipantID = oldID

        do {

            try modelContext.save()

        } catch {

            print("Could not migrate legacy participant: \(error)")
        }
    }

    // MARK: - Validate Selection

    private func validateSelectedParticipant() {

        guard !selectedParticipantID.isEmpty else { return }

        let stillExists = participants.contains {
            $0.participantID == selectedParticipantID
        }

        if !stillExists {
            selectedParticipantID = ""
        }
    }

    // MARK: - Request Participant Deletion

    private func deleteParticipants(at offsets: IndexSet) {

        guard let index = offsets.first else { return }

        deleteError = nil
        participantToDelete = participants[index]
        showDeleteAlert = true
    }

    // MARK: - Delete Participant and Recordings

    private func confirmDelete() {

        guard let participant = participantToDelete else {
            return
        }

        let participantID = participant.participantID

        let fileManager = FileManager.default

        var stagedDirectory: URL?

        do {

            // Locate Documents/Participants

            let documentsURL = fileManager.urls(
                for: .documentDirectory,
                in: .userDomainMask
            )[0]

            let participantsDirectory = documentsURL
                .appendingPathComponent(
                    "Participants",
                    isDirectory: true
                )

            let participantDirectory = participantsDirectory
                .appendingPathComponent(
                    participantID,
                    isDirectory: true
                )

            // Verify that the participant directory is directly
            // inside the Participants directory.

            guard participantDirectory
                .deletingLastPathComponent()
                .standardizedFileURL ==
                participantsDirectory.standardizedFileURL
            else {

                throw NSError(
                    domain: "ParticipantDeletion",
                    code: 1,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "Invalid participant directory."
                    ]
                )
            }

            // Temporarily move the recording folder.
            // This allows restoration if saving the SwiftData
            // deletion fails.

            if fileManager.fileExists(
                atPath: participantDirectory.path
            ) {

                let temporaryDirectory = participantsDirectory
                    .appendingPathComponent(
                        ".deleting-\(UUID().uuidString)",
                        isDirectory: true
                    )

                try fileManager.moveItem(
                    at: participantDirectory,
                    to: temporaryDirectory
                )

                stagedDirectory = temporaryDirectory
            }

            // Delete the SwiftData participant record.

            modelContext.delete(participant)

            try modelContext.save()

        } catch {

            // Restore the SwiftData changes.

            modelContext.rollback()

            // Restore the recording directory if possible.

            if let stagedDirectory = stagedDirectory {

                let documentsURL = fileManager.urls(
                    for: .documentDirectory,
                    in: .userDomainMask
                )[0]

                let originalDirectory = documentsURL
                    .appendingPathComponent(
                        "Participants",
                        isDirectory: true
                    )
                    .appendingPathComponent(
                        participantID,
                        isDirectory: true
                    )

                do {

                    if fileManager.fileExists(
                        atPath: stagedDirectory.path
                    ) {

                        try fileManager.moveItem(
                            at: stagedDirectory,
                            to: originalDirectory
                        )
                    }

                } catch {

                    deleteError = """
                    The participant could not be deleted, and the recording folder could not be restored. Please check your app's Documents/Participants folder.

                    \(error.localizedDescription)
                    """

                    participantToDelete = nil
                    return
                }
            }

            deleteError = """
            Could not delete participant \(participantID).

            \(error.localizedDescription)
            """

            participantToDelete = nil
            return
        }

        // MARK: - Successful Profile Deletion

        if selectedParticipantID == participantID {
            selectedParticipantID = ""
        }

        participantArchiveURL = nil
        participantExportError = nil

        print("Deleted participant profile: \(participantID)")

        // MARK: - Permanently Remove Recording Files

        if let stagedDirectory = stagedDirectory {

            do {

                try fileManager.removeItem(
                    at: stagedDirectory
                )

                print(
                    "Deleted all recordings for participant: \(participantID)"
                )

            } catch {

                deleteError = """
                The participant profile was deleted, but some recording files could not be removed.

                \(error.localizedDescription)
                """
            }
        }

        participantToDelete = nil
    }

    // MARK: - Export Participant Recordings

    private func exportAllParticipantRecordings() {

        guard !selectedParticipantID.isEmpty else {
            return
        }

        isExportingParticipant = true
        participantExportError = nil
        participantArchiveURL = nil

        do {

            let archiveURL =
                try ParticipantArchiveExporter.createArchive(
                    participantID: selectedParticipantID
                )

            participantArchiveURL = archiveURL

        } catch {

            participantExportError = error.localizedDescription
        }

        isExportingParticipant = false
    }
}

// MARK: - Participant Editor

private struct ParticipantEditorView: View {

    @Environment(\.modelContext)
    private var modelContext

    @Environment(\.dismiss)
    private var dismiss

    private let participant: Participant?

    @State private var participantID: String
    @State private var heightCm: String
    @State private var weightKg: String

    @State private var showDuplicateAlert = false
    @State private var showSaveError = false

    init(participant: Participant?) {

        self.participant = participant

        _participantID = State(
            initialValue: participant?.participantID ?? ""
        )

        _heightCm = State(
            initialValue: participant.map {
                String($0.heightCm)
            } ?? ""
        )

        _weightKg = State(
            initialValue: participant.map {
                String($0.weightKg)
            } ?? ""
        )
    }

    // MARK: - Normalized ID

    private var normalizedID: String {

        participantID
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
    }

    // MARK: - Validation

    private var isValid: Bool {

        guard
            let height = Double(heightCm),
            let weight = Double(weightKg)
        else {
            return false
        }

        return !normalizedID.isEmpty
            && (50...250).contains(height)
            && (10...500).contains(weight)
    }

    // MARK: - Editor Interface

    var body: some View {

        Form {

            Section("Participant Details") {

                TextField(
                    "Participant ID (e.g. P01)",
                    text: $participantID
                )
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            }

            Section("Body Measurements") {

                HStack {

                    Text("Height")

                    Spacer()

                    TextField("Height", text: $heightCm)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 100)

                    Text("cm")
                        .foregroundStyle(.secondary)
                }

                HStack {

                    Text("Weight")

                    Spacer()

                    TextField("Weight", text: $weightKg)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 100)

                    Text("kg")
                        .foregroundStyle(.secondary)
                }
            }

            Section {

                Button {

                    saveParticipant()

                } label: {

                    HStack {

                        Spacer()

                        Text(
                            participant == nil
                            ? "Add Participant"
                            : "Save Changes"
                        )
                        .fontWeight(.semibold)

                        Spacer()
                    }
                }
                .disabled(!isValid)
            }
        }
        .navigationTitle(
            participant == nil
            ? "New Participant"
            : "Edit Participant"
        )
        .navigationBarTitleDisplayMode(.inline)

        .toolbar {

            ToolbarItem(placement: .topBarLeading) {

                Button("Cancel") {
                    dismiss()
                }
            }
        }

        .alert(
            "Participant ID Already Exists",
            isPresented: $showDuplicateAlert
        ) {

            Button("OK", role: .cancel) {}

        } message: {

            Text("Please choose a unique participant ID.")
        }

        .alert(
            "Could Not Save",
            isPresented: $showSaveError
        ) {

            Button("OK", role: .cancel) {}

        } message: {

            Text(
                "The participant could not be saved. Please try again."
            )
        }
    }

    // MARK: - Save Participant

    private func saveParticipant() {

        guard
            let height = Double(heightCm),
            let weight = Double(weightKg)
        else {
            return
        }

        let descriptor = FetchDescriptor<Participant>()

        do {

            let existingParticipants =
                try modelContext.fetch(descriptor)

            let duplicate = existingParticipants.contains {

                $0.participantID == normalizedID
                    && $0 !== participant
            }

            guard !duplicate else {

                showDuplicateAlert = true
                return
            }

            if let participant {

                participant.participantID = normalizedID
                participant.heightCm = height
                participant.weightKg = weight

            } else {

                let newParticipant = Participant(
                    participantID: normalizedID,
                    heightCm: height,
                    weightKg: weight
                )

                modelContext.insert(newParticipant)
            }

            try modelContext.save()

            dismiss()

        } catch {

            print("Participant save error: \(error)")
            showSaveError = true
        }
    }
}

