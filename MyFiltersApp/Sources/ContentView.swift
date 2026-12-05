import SwiftUI
import PhotosUI
import Photos
import AVFoundation
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers
import Combine

// MARK: - Filter Manager
@MainActor
final class FilterManager: ObservableObject {
    @Published var selectedPresetId: String = "original"
    @Published var intensity: Double = 0.75
    @Published var adjustments = AWAdjustmentsState()

    func reset() {
        selectedPresetId = "original"
        intensity = 0.75
        adjustments = AWAdjustmentsState()
    }
}

// MARK: - Main ContentView (Arabic Classic UI + Smooth Sliders)
struct ContentView: View {
    @EnvironmentObject private var filterManager: FilterManager
    @Environment(\.layoutDirection) private var layoutDirection

    @State private var photoItem: PhotosPickerItem?
    @State private var videoItem: PhotosPickerItem?

    @State private var originalImage: UIImage?
    @State private var previewImage: UIImage?
    @State private var videoURL: URL?

    @State private var isComparingHold: Bool = false
    @State private var showAdjustmentsSheet: Bool = false
    @State private var showSettingsSheet: Bool = false
    @State private var statusMessage: String?
    @State private var renderTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 10) {
                topActionBar

                previewArea

                bottomFiltersBar

                if let statusMessage {
                    Text(statusMessage)
                        .font(.caption.bold())
                        .foregroundColor(.orange)
                        .lineLimit(2)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .environment(\.layoutDirection, layoutDirection)
        .sheet(isPresented: $showAdjustmentsSheet) {
            adjustmentsDrawer
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSettingsSheet) {
            settingsDrawer
                .presentationDetents([.medium])
        }
        .onChange(of: photoItem) { newItem in
            guard let newItem else { return }
            Task { await loadPhoto(from: newItem) }
        }
        .onChange(of: videoItem) { newItem in
            guard let newItem else { return }
            Task { await loadVideo(from: newItem) }
        }
        .onChange(of: filterManager.selectedPresetId) { _ in
            schedulePreviewRender(fast: false)
        }
