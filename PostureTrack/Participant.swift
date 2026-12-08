//
//  Participant.swift
//  PostureTrack
//
//  Created by Jiatong Li on 11/20/26.
//



import Foundation
import SwiftData

@Model
final class Participant {
    @Attribute(.unique)
    var participantID: String

    var heightCm: Double
    var weightKg: Double
    var dateAdded: Date

    init(
        participantID: String,
        heightCm: Double,
        weightKg: Double
    ) {
        self.participantID = participantID
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.dateAdded = Date()
    }
}
