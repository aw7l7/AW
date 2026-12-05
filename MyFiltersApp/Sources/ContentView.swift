import PhotosUI
import SwiftUI
import Photos
import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers

// MARK: - Main Content View
struct ContentView: View {
    @Environment(\.readingDirection) var readingDirection
    @StateObject private var filterManager = FilterManager()

    @State private var selectedImage: UIImage?
    @State private var selectedVideo: URL?
    @State private var isShowingPhotoPicker = false
    @State private var isShowingCamera = false
    @State private var isShowingVideoPicker = false
    @State private var showSettings = false
    @State private var showComparison = false
    @State private var comparisonMode: ComparisonMode?
    @State private var showSaveAlert = false
    @State private var saveSuccess = false

    private var saveAlertMessage: String {
        saveSuccess ? AWStrings.savedSuccessfully.rawValue : AWStrings.errorSaving.rawValue
    }

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 0) {
                    // MARK: - Top Toolbar
                    topToolbar
                        .padding(.horizontal)
                        .padding(.top, 8)

                    // MARK: - Image/Video Preview
                    PreviewView(selectedImage: $selectedImage, selectedVideo:$selectedVideo)
                        .frame(maxHeight: 420)
                        .padding()

                    // MARK: - Bottom Filter Category Bar
                    filterCategoryBar
                        .padding(.horizontal)
                        .padding(.vertical, 8)
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(.hidden, for: .navigationBar)
                .confirmationDialog(AWStrings.comparison.rawValue, isPresented: $showComparison) {
                    Button(AWStrings.beforeAfter.rawValue) { comparisonMode = .beforeAfter }
                    Button(AWStrings.sideBySide.rawValue) { comparisonMode = .sideBySide }
                    Button(AWStrings.cancel.rawValue, role: .cancel) { }
                } message: {
                    Text(AWStrings.chooseComparisonMode.rawValue)
                }
                .sheet(isPresented: $isShowingPhotoPicker) {
                    PhotoPicker(selectedImage: $selectedImage, originalImage:$filterManager.originalImage)
                }
                .sheet(isPresented: $isShowingCamera) {
                    CameraView(selectedImage: $selectedImage)
                }
                .sheet(isPresented: $isShowingVideoPicker) {
                    VideoPicker(selectedVideo: $selectedVideo)
                }
                .sheet(isPresented: $showSettings) {
                    SettingsView()
                        .environmentObject(filterManager)
                        .environment(\.layoutDirection, readingDirection == .rightToLeft ? .rightToLeft : .leftToRight)
                }
                .alert(AWStrings.save.rawValue, isPresented: $showSaveAlert) {
                    Button("موافق", role: .cancel) { }
                } message: {
                    Text(saveAlertMessage)
                }
            }
            .onChange(of: selectedImage) { _, newImage in
                if let image = newImage {
                    filterManager
