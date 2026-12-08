//
//  SessionShareSheet.swift
//  PostureTrack
//
//  Created by Jiatong Li on 11/20/26.
//



import SwiftUI
import UIKit

struct SessionShareSheet: UIViewControllerRepresentable {
    let urls: [URL]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(
            activityItems: urls,
            applicationActivities: nil
        )
    }

    func updateUIViewController(
        _ controller: UIActivityViewController,
        context: Context
    ) {}
}
