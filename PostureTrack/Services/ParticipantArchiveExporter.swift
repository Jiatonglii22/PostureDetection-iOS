//
//  ParticipantArchiveExporter.swift
//  PostureTrack
//
//  Created by Jiatong Li on 11/20/26.
//



import Foundation
import ZIPFoundation

enum ParticipantArchiveExporter {

    enum ExportError: LocalizedError {
        case noRecordings
        case couldNotCreateArchive

        var errorDescription: String? {
            switch self {
            case .noRecordings:
                return "No CSV recordings were found for this participant."
            case .couldNotCreateArchive:
                return "Could not create the ZIP archive."
            }
        }
    }

    static func createArchive(participantID: String) throws -> URL {
        let fileManager = FileManager.default

        let documents = fileManager.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]

        let participantsFolder = documents
            .appendingPathComponent("Participants", isDirectory: true)

        let participantFolder = participantsFolder
            .appendingPathComponent(participantID, isDirectory: true)

        guard fileManager.fileExists(
            atPath: participantFolder.path
        ) else {
            throw ExportError.noRecordings
        }

        // Find all CSV files in all session/trial subfolders.
        guard let enumerator = fileManager.enumerator(
            at: participantFolder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            throw ExportError.noRecordings
        }

        let csvFiles = enumerator.compactMap { $0 as? URL }
            .filter { $0.pathExtension.lowercased() == "csv" }

        guard !csvFiles.isEmpty else {
            throw ExportError.noRecordings
        }

        let archiveURL = participantsFolder
            .appendingPathComponent(
                "\(participantID)_all_recordings.zip"
            )

        // Replace an older archive if one exists.
        if fileManager.fileExists(atPath: archiveURL.path) {
            try fileManager.removeItem(at: archiveURL)
        }

        guard let archive = Archive(
            url: archiveURL,
            accessMode: .create
        ) else {
            throw ExportError.couldNotCreateArchive
        }

        for fileURL in csvFiles {
            let relativePath = String(
                fileURL.path.dropFirst(
                    participantFolder.path.count + 1
                )
            )

            try archive.addEntry(
                with: relativePath,
                relativeTo: participantFolder
            )
        }

        return archiveURL
    }
}
