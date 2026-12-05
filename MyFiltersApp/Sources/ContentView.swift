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
                    filterManager.originalImage = image
                    filterManager.filteredImage = image
                    filterManager.appliedFilters = []
                }
            }
            .onChange(of: selectedVideo) { _, newURL in
                if let url = newURL {
                    filterManager.originalVideoURL = url
                    filterManager.filteredVideoURL = url
                }
            }
        }
        .environment(\.layoutDirection, readingDirection == .rightToLeft ? .rightToLeft : .leftToRight)
    }

    // MARK: - Top Toolbar
    private var topToolbar: some View {
        HStack(spacing: 12) {
            Button(AWStrings.undo.rawValue) {
                filterManager.undo()
            }
            .buttonStyle(.bordered)
            .tint(.gray)

            Button(AWStrings.selectImage.rawValue) {
                isShowingPhotoPicker = true
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)

            Button(AWStrings.selectVideo.rawValue) {
                isShowingVideoPicker = true
            }
            .buttonStyle(.bordered)
            .tint(.green)

            Button(AWStrings.settings.rawValue) {
                showSettings = true
            }
            .buttonStyle(.bordered)
            .tint(.purple)

            Button(AWStrings.save.rawValue) {
                saveFilteredImage()
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
        }
        .background(Color.gray.opacity(0.3))
        .cornerRadius(12)
    }

    // MARK: - Filter Category Bar
    private var filterCategoryBar: some View {
        HStack(spacing: 4) {
            ForEach(FilterCategory.allCases) { category in
                FilterCategoryButton(category: category, isSelected: filterManager.currentCategory == category) {
                    withAnimation { filterManager.currentCategory = category }
                }
            }
        }
        .background(Color.gray.opacity(0.2))
        .cornerRadius(12)
    }

    // MARK: - Save Function
    private func saveFilteredImage() {
        guard let image = filterManager.filteredImage ?? selectedImage else { return }

        PHPhotoLibrary.requestAuthorization { status in
            if status == .authorized || status == .limited {
                PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAsset(from: image)
                } completionHandler: { success, error in
                    DispatchQueue.main.async {
                        if let error = error
