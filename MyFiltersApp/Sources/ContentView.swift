import SwiftUI
import Photos
import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins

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
                .confirmationDialog(AWStrings.comparison.arabic, isPresented: $showComparison) {
                    Button(AWStrings.beforeAfter.arabic) { comparisonMode = .beforeAfter }
                    Button(AWStrings.sideBySide.arabic) { comparisonMode = .sideBySide }
                    Button(AWStrings.cancel.arabic, role: .cancel) { }
                } message: {
                    Text(AWStrings.chooseComparisonMode.arabic)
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
                .alert(AWStrings.save.arabic, isPresented: $showSaveAlert) {
                    Button("موافق", role: .cancel) { }
                } message: {
                    if saveSuccess {
                        Text(AWStrings.savedSuccessfully.arabic)
                    } else {
                        Text(AWStrings.errorSaving.arabic)
                    }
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
            Button(AWStrings.undo.arabic) {
                filterManager.undo()
            }
            .buttonStyle(.bordered)
            .tint(.gray)

            Button(AWStrings.selectImage.arabic) {
                isShowingPhotoPicker = true
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)

            Button(AWStrings.selectVideo.arabic) {
                isShowingVideoPicker = true
            }
            .buttonStyle(.bordered)
            .tint(.green)

            Button(AWStrings.settings.arabic) {
                showSettings = true
            }
            .buttonStyle(.bordered)
            .tint(.purple)

            Button(AWStrings
