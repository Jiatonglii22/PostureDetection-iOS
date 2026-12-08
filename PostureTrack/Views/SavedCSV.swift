
import SwiftUI
import UIKit

// MARK: - Saved CSV File

private struct SavedCSV: Identifiable {

    let url: URL
    let fileSize: Int64

    var id: String {
        url.absoluteString
    }

    var exists: Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    var isValid: Bool {

        guard exists,
              fileSize > 0,
              let contents = try? String(
                contentsOf: url,
                encoding: .utf8
              )
        else {
            return false
        }

        // A valid CSV should contain a header and at least one data row.
        return contents.split(whereSeparator: \.isNewline).count > 1
    }

    var displayName: String {
        url.lastPathComponent
    }

    var formattedSize: String {
        ByteCountFormatter.string(
            fromByteCount: fileSize,
            countStyle: .file
        )
    }
}


// MARK: - Saved Trial

private struct SavedTrial: Identifiable {

    let folderURL: URL
    let files: [SavedCSV]
    let modifiedDate: Date

    var id: String {
        folderURL.absoluteString
    }

    var displayName: String {
        folderURL.lastPathComponent
    }

    var validFiles: [SavedCSV] {
        files.filter { $0.isValid }
    }

    var invalidFiles: [SavedCSV] {
        files.filter { !$0.isValid }
    }
}


// MARK: - Share Payload

private struct SharePayload: Identifiable {

    let id = UUID()
    let urls: [URL]
}


// MARK: - Recording History View

struct RecordingHistoryView: View {
    
    let participantID: String
    
    @State private var recordings: [SavedTrial] = []
    
    @State private var selectedTrialIDs: Set<String> = []
    
    @State private var sharePayload: SharePayload?
    
    @State private var errorMessage = ""
    
    @State private var showingError = false
    
    
    // MARK: - Selected Files
    
    private var selectedFileURLs: [URL] {
        
        recordings
            .filter { selectedTrialIDs.contains($0.id) }
            .flatMap { $0.validFiles }
            .map { $0.url }
    }
    
    
    var body: some View {
        
        List {
            
            // MARK: Participant
            
            Section("Participant") {
                
                Text(participantID)
                    .font(.headline)
                
                Text("Select recordings below to export their CSV files.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            
            // MARK: Recordings
            
            Section("Saved Recordings") {
                
                if recordings.isEmpty {
                    
                    ContentUnavailableView(
                        "No Recordings Found",
                        systemImage: "folder",
                        description: Text(
                            "No saved CSV recordings were found for this participant."
                        )
                    )
                    
                } else {
                    
                    ForEach(recordings) { trial in
                        
                        VStack(alignment: .leading, spacing: 10) {
                            
                            // Trial selection
                            
                            Button {
                                toggleSelection(for: trial)
                            } label: {
                                
                                HStack {
                                    
                                    Image(
                                        systemName: selectedTrialIDs.contains(trial.id)
                                        ? "checkmark.circle.fill"
                                        : "circle"
                                    )
                                    .foregroundStyle(
                                        selectedTrialIDs.contains(trial.id)
                                        ? .blue
                                        : .secondary
                                    )
                                    
                                    VStack(alignment: .leading, spacing: 4) {
                                        
                                        Text(trial.displayName)
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                            .foregroundStyle(.primary)
                                        
                                        Text(
                                            "\(trial.validFiles.count) of \(trial.files.count) valid CSV files"
                                        )
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            
                            
                            // Individual CSV files
                            
                            ForEach(trial.files) { file in
                                
                                HStack(spacing: 8) {
                                    
                                    Image(
                                        systemName: file.isValid
                                        ? "doc.text.fill"
                                        : "exclamationmark.triangle.fill"
                                    )
                                    .foregroundStyle(
                                        file.isValid
                                        ? .green
                                        : (file.exists ? .orange : .red)
                                    )
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        
                                        Text(file.displayName)
                                            .font(.caption)
                                            .lineLimit(2)
                                        
                                        Text(
                                            file.isValid
                                            ? file.formattedSize
                                            : (
                                                file.exists
                                                ? "Empty or header-only file"
                                                : "Missing file"
                                            )
                                        )
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    }
                                    
                                    Spacer()
                                    
                                    if file.isValid {
                                        
                                        ShareLink(item: file.url) {
                                            Image(systemName: "square.and.arrow.up")
                                                .font(.caption)
                                        }
                                    }
                                }
                                .padding(.leading, 28)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
            
            
            // MARK: Export Controls
            
            Section("Export Selected Recordings") {
                
                HStack {
                    
                    Button("Select All") {
                        
                        selectedTrialIDs = Set(
                            recordings
                                .filter { !$0.validFiles.isEmpty }
                                .map { $0.id }
                        )
                    }
                    
                    Spacer()
                    
                    Button("Clear Selection") {
                        selectedTrialIDs.removeAll()
                    }
                    .foregroundStyle(.red)
                }
                
                
                Text(
                    "\(selectedTrialIDs.count) recordings selected"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                
                
                Text(
                    "\(selectedFileURLs.count) valid CSV files ready to export"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                
                
                Button {
                    exportSelected()
                } label: {
                    
                    Label(
                        "Export Selected CSV Files",
                        systemImage: "square.and.arrow.up"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedFileURLs.isEmpty)
            }
            
            
            // MARK: Refresh
            
            Section {
                
                Button {
                    loadRecordings()
                } label: {
                    
                    Label(
                        "Refresh Recordings",
                        systemImage: "arrow.clockwise"
                    )
                }
            }
        }
        .navigationTitle("Recording History")
        .navigationBarTitleDisplayMode(.inline)
        
        .onAppear {
            loadRecordings()
        }
        
        // Present the share sheet with the actual selected URLs.
        .sheet(item: $sharePayload) { payload in
            
            ActivityViewController(
                activityItems: payload.urls
            )
            .ignoresSafeArea()
        }
        
        .alert(
            "Export Error",
            isPresented: $showingError
        ) {
            
            Button("OK", role: .cancel) { }
            
        } message: {
            
            Text(errorMessage)
        }
    }
    
    
    // MARK: - Toggle Selection
    
    private func toggleSelection(for trial: SavedTrial) {
        
        guard !trial.validFiles.isEmpty else {
            return
        }
        
        if selectedTrialIDs.contains(trial.id) {
            
            selectedTrialIDs.remove(trial.id)
            
        } else {
            
            selectedTrialIDs.insert(trial.id)
        }
    }
    
    
    // MARK: - Load Recordings
    
    private func loadRecordings() {
        
        recordings.removeAll()
        selectedTrialIDs.removeAll()
        
        let documentsURL = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]
        
        let participantFolder = documentsURL
            .appendingPathComponent("Participants")
            .appendingPathComponent(safeFolderName(participantID))
        
        print("========== RECORDING HISTORY DEBUG ==========")
        print("Participant:", participantID)
        print("Searching folder:", participantFolder.path)
        
        guard FileManager.default.fileExists(
            atPath: participantFolder.path
        ) else {
            
            print("Participant folder does not exist.")
            
            return
        }
        
        let fileManager = FileManager.default
        
        guard let sessionFolders = try? fileManager.contentsOfDirectory(
            at: participantFolder,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            
            print("Could not read participant folder.")
            
            return
        }
        
        
        var loadedRecordings: [SavedTrial] = []
        
        
        // Iterate through session folders.
        
        for sessionFolder in sessionFolders {
            
            let isSessionDirectory =
            (try? sessionFolder.resourceValues(
                forKeys: [.isDirectoryKey]
            ).isDirectory) ?? false
            
            guard isSessionDirectory else {
                continue
            }
            
            
            guard let trialFolders = try? fileManager.contentsOfDirectory(
                at: sessionFolder,
                includingPropertiesForKeys: [
                    .isDirectoryKey,
                    .contentModificationDateKey
                ],
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }
            
            
            // Iterate through individual trial folders.
            
            for trialFolder in trialFolders {
                
                let isTrialDirectory =
                (try? trialFolder.resourceValues(
                    forKeys: [.isDirectoryKey]
                ).isDirectory) ?? false
                
                guard isTrialDirectory else {
                    continue
                }
                
                
                // The folder name ends with the recording timestamp.
                // Remove that timestamp to recover the CSV base name.
                
                let folderName = trialFolder.lastPathComponent
                
                guard let separator = folderName.lastIndex(of: "_") else {
                    continue
                }
                
                let baseName = String(
                    folderName[..<separator]
                )
                
                
                // Expected CSV files from CSVExporter.swift.
                
                let expectedNames = [
                    
                    "\(baseName).csv",
                    
                    "\(baseName)_headphone.csv",
                    
                    "\(baseName)_metadata.csv"
                ]
                
                
                let csvFiles: [SavedCSV] = expectedNames.map { name in
                    
                    let fileURL = trialFolder.appendingPathComponent(name)
                    
                    let size = (
                        try? fileURL.resourceValues(
                            forKeys: [.fileSizeKey]
                        ).fileSize
                    ) ?? 0
                    
                    return SavedCSV(
                        url: fileURL,
                        fileSize: Int64(size)
                    )
                }
                
                
                let modifiedDate = (
                    try? trialFolder.resourceValues(
                        forKeys: [.contentModificationDateKey]
                    ).contentModificationDate
                ) ?? Date.distantPast
                
                
                let trial = SavedTrial(
                    folderURL: trialFolder,
                    files: csvFiles,
                    modifiedDate: modifiedDate
                )
                
                loadedRecordings.append(trial)
                
                
                // Debug output.
                
                print("----------------------------------------")
                print("Trial:", folderName)
                
                for file in csvFiles {
                    
                    print("File:", file.displayName)
                    print("Exists:", file.exists)
                    print("Size:", file.fileSize)
                    print("Valid:", file.isValid)
                    print("Path:", file.url.path)
                }
            }
        }
        
        
        recordings = loadedRecordings.sorted {
            $0.modifiedDate > $1.modifiedDate
        }
        
        
        print("----------------------------------------")
        print("Total recordings found:", recordings.count)
        print("========================================")
    }
    
    
    // MARK: - Export Selected Files
    
    private func exportSelected() {
        
        let urls = selectedFileURLs
        
        print("========== EXPORT DEBUG ==========")
        print("Selected recordings:", selectedTrialIDs.count)
        print("Files to export:", urls.count)
        
        
        for url in urls {
            
            let exists = FileManager.default.fileExists(
                atPath: url.path
            )
            
            let size = (
                try? url.resourceValues(
                    forKeys: [.fileSizeKey]
                ).fileSize
            ) ?? 0
            
            print("File:", url.lastPathComponent)
            print("Exists:", exists)
            print("Size:", size)
            print("URL:", url.path)
        }
        
        
        guard !urls.isEmpty else {
            
            errorMessage = "No valid CSV files are available to export."
            
            showingError = true
            
            return
        }
        
        
        // Confirm that all selected URLs still exist.
        
        let validURLs = urls.filter {
            FileManager.default.fileExists(atPath: $0.path)
        }
        
        
        guard !validURLs.isEmpty else {
            
            errorMessage = "The selected CSV files could not be found."
            
            showingError = true
            
            return
        }
        
        
        print("Presenting Share Sheet...")
        print("Number of files:", validURLs.count)
        
        
        // Assign the payload directly to the sheet item.
        sharePayload = SharePayload(urls: validURLs)
    }
    
    
    // MARK: - Folder Name Sanitization
    

    private func safeFolderName(_ value: String) -> String {

        let allowedCharacters = CharacterSet.alphanumerics
            .union(CharacterSet(charactersIn: "_-"))

        let cleaned = String(
            value.unicodeScalars.map { scalar in
                allowedCharacters.contains(scalar) ? Character(scalar) : "_"
            }
        )

        return cleaned
    }
}


// MARK: - UIKit Share Sheet

private struct ActivityViewController: UIViewControllerRepresentable {

    let activityItems: [URL]


    func makeUIViewController(
        context: Context
    ) -> UIActivityViewController {

        print("========== SHARE SHEET ==========")
        print("Activity items:", activityItems.count)

        for url in activityItems {
            print("Sharing:", url.lastPathComponent)
        }


        let controller = UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: nil
        )


        // Configure the popover presentation for iPad.

        if let popover = controller.popoverPresentationController {

            popover.sourceView = controller.view

            popover.sourceRect = CGRect(
                x: controller.view.bounds.midX,
                y: controller.view.bounds.midY,
                width: 0,
                height: 0
            )

            popover.permittedArrowDirections = []
        }


        controller.completionWithItemsHandler = {
            activityType,
            completed,
            returnedItems,
            error in

            print("========== SHARE RESULT ==========")
            print("Activity:", activityType?.rawValue ?? "None")
            print("Completed:", completed)
            print("Returned items:", returnedItems?.count ?? 0)

            if let error = error {
                print("Share error:", error.localizedDescription)
            }
        }


        return controller
    }


    func updateUIViewController(
        _ uiViewController: UIActivityViewController,
        context: Context
    ) {
        // No update required.
    }
}

