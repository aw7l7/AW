import PhotosUI
import SwiftUI
import Photos
import AVFoundation
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers

// MARK: - Main Content View
struct ContentView: View {
    @Environment(\.layoutDirection) var layoutDirection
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

    private var isRTL: Bool {
        layoutDirection == .rightToLeft
    }

    private var saveAlertMessage: String {
        saveSuccess ? AWStrings.savedSuccessfully.rawValue : AWStrings.errorSaving.rawValue
    }

    private var previewDisplayImage: UIImage? {
        filterManager.filteredImage ?? selectedImage
    }

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 12) {
                    // MARK: - Top Toolbar
                    topToolbar
                        .padding(.horizontal, 12)
                        .padding(.top, 8)

                    // MARK: - Image/Video Preview
                    PreviewView(
                        displayImage: previewDisplayImage,
                        selectedVideo: $selectedVideo
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 12)

                    // MARK: - Bottom Filter Category Bar
                    filterCategoryBar
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                }
                .navigationBarTitleDisplayMode(.inline)
                .navigationBarHidden(true)
                .confirmationDialog(AWStrings.comparison.rawValue, isPresented: $showComparison) {
                    Button(AWStrings.beforeAfter.rawValue) { comparisonMode = .beforeAfter }
                    Button(AWStrings.sideBySide.rawValue) { comparisonMode = .sideBySide }
                    Button(AWStrings.cancel.rawValue, role: .cancel) { }
                } message: {
                    Text(AWStrings.chooseComparisonMode.rawValue)
                }
                .sheet(isPresented: $isShowingPhotoPicker) {
                    PhotoPicker(selectedImage: $selectedImage, originalImage: $filterManager.originalImage)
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
                        .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
                }
                .alert(AWStrings.save.rawValue, isPresented: $showSaveAlert) {
                    Button("موافق", role: .cancel) { }
                } message: {
                    Text(saveAlertMessage)
                }
            }
            .onChange(of: selectedImage) { newImage in
                if let image = newImage {
                    filterManager.originalImage = image
                    filterManager.filteredImage = image
                    filterManager.appliedFilters = []
                    selectedVideo = nil
                }
            }
            .onChange(of: selectedVideo) { newURL in
                if let url = newURL {
                    filterManager.originalVideoURL = url
                    filterManager.filteredVideoURL = url
                    selectedImage = nil
                    filterManager.originalImage = nil
                    filterManager.filteredImage = nil
                }
            }
        }
        .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
    }

    // MARK: - Top Toolbar
    private var topToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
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
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity)
        .background(Color.gray.opacity(0.25))
        .cornerRadius(14)
    }

    // MARK: - Filter Category Bar
    private var filterCategoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(FilterCategory.allCases) { category in
                    FilterCategoryButton(category: category, isSelected: filterManager.currentCategory == category) {
                        withAnimation {
                            filterManager.currentCategory = category
                            if category == .original {
                                filterManager.filteredImage = filterManager.originalImage
                                filterManager.appliedFilters = []
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity)
        .background(Color.gray.opacity(0.2))
        .cornerRadius(14)
    }

    // MARK: - Save Function
    private func saveFilteredImage() {
        guard let image = filterManager.filteredImage ?? selectedImage else {
            saveSuccess = false
            showSaveAlert = true
            return
        }

        let performSave = {
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }) { success, error in
                DispatchQueue.main.async {
                    if let error = error {
                        print("Error saving: \(error.localizedDescription)")
                        self.saveSuccess = false
                    } else {
                        self.saveSuccess = success
                    }
                    self.showSaveAlert = true
                }
            }
        }

        if #available(iOS 14, *) {
            let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
            if status == .authorized || status == .limited {
                performSave()
            } else if status == .notDetermined {
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { newStatus in
                    DispatchQueue.main.async {
                        if newStatus == .authorized || newStatus == .limited {
                            performSave()
                        } else {
                            self.saveSuccess = false
                            self.showSaveAlert = true
                        }
                    }
                }
            } else {
                saveSuccess = false
                showSaveAlert = true
            }
        } else {
            PHPhotoLibrary.requestAuthorization { status in
                DispatchQueue.main.async {
                    if status == .authorized {
                        performSave()
                    } else {
                        self.saveSuccess = false
                        self.showSaveAlert = true
                    }
                }
            }
        }
    }
}

// MARK: - Filter Manager
@MainActor
class FilterManager: ObservableObject {
    @Published var originalImage: UIImage?
    @Published var filteredImage: UIImage?
    @Published var appliedFilters: [BuiltInFilter] = []
    @Published var currentCategory: FilterCategory = .original
    @Published var filterIntensity: Double = 0.7
    @Published var originalVideoURL: URL?
    @Published var filteredVideoURL: URL?

    private let context = CIContext()

    func applyFilter(_ filter: BuiltInFilter) {
        guard let sourceImage = originalImage,
              let ciImage = CIImage(image: sourceImage) else { return }

        let amount = Float(filterIntensity)
        let colorFilter = CIFilter.colorControls()
        colorFilter.inputImage = ciImage

        var resultCIImage: CIImage?

        switch filter {
        case .a100:
            colorFilter.brightness = 0.05 * amount
            colorFilter.contrast = 1.0 + (0.2 * amount)
            colorFilter.saturation = 1.0 + (0.1 * amount)
            resultCIImage = colorFilter.outputImage

        case .a110:
            colorFilter.brightness = -0.05 * amount
            colorFilter.contrast = 1.0 + (0.15 * amount)
            colorFilter.saturation = 1.0 + (0.3 * amount)
            resultCIImage = colorFilter.outputImage

        case .a200:
            colorFilter.brightness = -0.1 * amount
            colorFilter.contrast = 1.0 + (0.3 * amount)
            colorFilter.saturation = 1.0 - (0.1 * amount)

            let tintFilter = CIFilter.colorMonochrome()
            tintFilter.inputImage = colorFilter.outputImage ?? ciImage
            tintFilter.color = CIColor(red: 0.0, green: 0.2, blue: 0.5)
            tintFilter.intensity = amount
            resultCIImage = tintFilter.outputImage
        }

        if let output = resultCIImage,
           let cgImage = context.createCGImage(output, from: output.extent) {
            filteredImage = UIImage(cgImage: cgImage, scale: sourceImage.scale, orientation: sourceImage.imageOrientation)
            appliedFilters = [filter]
        }
    }

    func undo() {
        if appliedFilters.isEmpty {
            filteredImage = originalImage
        } else {
            appliedFilters.removeLast()
            if let lastFilter = appliedFilters.last {
                applyFilter(lastFilter)
            } else {
                filteredImage = originalImage
            }
        }
    }
}

// MARK: - Filter Category Button
struct FilterCategoryButton: View {
    let category: FilterCategory
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(category.arabic)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .foregroundColor(isSelected ? .white : .primary)
                .padding(.vertical, 8)
                .padding(.horizontal, 16)
                .background(isSelected ? Color.blue : Color.gray.opacity(0.2))
                .cornerRadius(20)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview View
struct PreviewView: View {
    let displayImage: UIImage?
    @Binding var selectedVideo: URL?

    var body: some View {
        ZStack {
            if let image = displayImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .cornerRadius(12)
            } else if let videoURL = selectedVideo {
                VideoPreview(url: videoURL)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .cornerRadius(12)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 60))
                        .foregroundColor(.gray)
                    Text("Select an image or video")
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.gray.opacity(0.25))
        .cornerRadius(14)
    }
}

// MARK: - Video Preview
struct VideoPreview: View {
    let url: URL
    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            if let player = player {
                VideoPlayer(player: player)
                    .onAppear {
                        player.play()
                    }
                    .onDisappear {
                        player.pause()
                    }
            } else {
                ProgressView()
                    .tint(.white)
            }
        }
        .onAppear {
            let newPlayer = AVPlayer(url: url)
            newPlayer.isMuted = false
            self.player = newPlayer
            newPlayer.play()
        }
        .onChange(of: url) { newURL in
            player?.pause()
            let newPlayer = AVPlayer(url: newURL)
            self.player = newPlayer
            newPlayer.play()
        }
    }
}

// MARK: - Photo Picker
struct PhotoPicker: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?
    @Binding var originalImage: UIImage?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1
        config.preferredAssetRepresentationMode = .current

        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: PhotoPicker

        init(_ parent: PhotoPicker) {
            self.parent = parent
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)

            guard let result = results.first else { return }

            result.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
                guard let image = object as? UIImage else { return }

                DispatchQueue.main.async {
                    self?.parent.selectedImage = image
                    self?.parent.originalImage = image
                }
            }
        }
    }
}

// MARK: - Video Picker
struct VideoPicker: UIViewControllerRepresentable {
    @Binding var selectedVideo: URL?
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .videos
        config.selectionLimit = 1

        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        private let parent: VideoPicker

        init(_ parent: VideoPicker) {
            self.parent = parent
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            parent.dismiss()
            guard let provider = results.first?.itemProvider else { return }

            let movieType = UTType.movie.identifier
            if provider.hasItemConformingToTypeIdentifier(movieType) {
                provider.loadFileRepresentation(forTypeIdentifier: movieType) { url, _ in
                    guard let url = url else { return }
                    let tempURL = FileManager.default.temporaryDirectory
                        .appendingPathComponent(UUID().uuidString)
                        .appendingPathExtension(url.pathExtension.isEmpty ? "mov" : url.pathExtension)
                    do {
                        if FileManager.default.fileExists(atPath: tempURL.path) {
                            try FileManager.default.removeItem(at: tempURL)
                        }
                        try FileManager.default.copyItem(at: url, to: tempURL)
                        DispatchQueue.main.async {
                            self.parent.selectedVideo = tempURL
                        }
                    } catch {
                        print("Error copying video: \(error.localizedDescription)")
                    }
                }
            }
        }
    }
}

// MARK: - Camera View
struct CameraView: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        picker.mediaTypes = ["public.image", "public.movie"]
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraView

        init(_ parent: CameraView) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let editedImage = info[.editedImage] as? UIImage {
                parent.selectedImage = editedImage
            } else if let originalImage = info[.originalImage] as? UIImage {
                parent.selectedImage = originalImage
            }
            picker.dismiss(animated: true)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}

// MARK: - Settings View
struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var filterManager: FilterManager

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text(AWStrings.settings.rawValue)
                    .font(.title)
                    .foregroundColor(.white)
                    .padding()

                // Filter intensity slider
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Text("0%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Slider(value: $filterManager.filterIntensity, in: 0...1, step: 0.01)
                            .accentColor(.yellow)
                        Text("100%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Text("\(Int(filterManager.filterIntensity * 100))%")
                        .font(.headline)
                        .foregroundColor(.white)
                }
                .padding(.horizontal)

                // Preset filters section
                VStack(spacing: 12) {
                    Text("الفلاتر المحفوظة")
                        .font(.headline)
                        .foregroundColor(.white)

                    HStack(spacing: 8) {
                        ForEach(BuiltInFilter.allCases) { filter in
                            Button(action: {
                                filterManager.applyFilter(filter)
                            }) {
                                HStack(spacing: 8) {
                                    Image(systemName: "\(filter.rawValue.lowercased()).circle")
                                        .foregroundColor(.white)
                                    Text(filter.arabic)
                                        .font(.subheadline)
                                        .foregroundColor(.white)
                                }
                                .padding(12)
                                .background(filterManager.appliedFilters.contains(filter) ? Color.blue : Color.gray.opacity(0.3))
                                .cornerRadius(10)
                            }
                        }
                    }
                }

                Spacer()

                // Bottom signature
                HStack {
                    Spacer()
                    Text("صُنع بحُب احمد السهلي")
                        .font(.footnote)
                        .foregroundColor(.gray)
                }
                .padding()
            }
            .background(Color.black.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarHidden(true)
        }
    }
}
