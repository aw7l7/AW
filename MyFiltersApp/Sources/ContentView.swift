import SwiftUI
import Photos
import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins

// MARK: - Arabic Strings
enum AWStrings: String {
    case appName = "AW"
    case selectImage = "اختر صورة"
    case selectVideo = "اختر فيديو"
    case camera = "كاميرا"
    case photoLibrary = "مكتبة الصور"
    case undo = "تراجع"
    case settings = "إعدادات"
    case save = "حفظ"
    case share = "مشاركة"
    case filterIntensity = "قوة الفلتر"
    case original = "أصلي"
    case filtered = "معالج"
    case comparison = "المقارنة"
    case beforeAfter = "قبل/بعد"
    case sideBySide = "جانباً بجانب"
    case savedSuccessfully = "تم الحفظ بنجاح"
    case errorSaving = "حدث خطأ أثناء الحفظ"
    case chooseComparisonMode = "اختر نمط المقارنة"
    case cinematic = "سينمائي"
    case darkroom = "دارك روم"
    case a100 = "A100"
    case a110 = "A110"
    case a200 = "A200"
    case originalFilter = "أصلي"
    case cancel = "إلغاء"

    var arabic: String { rawValue }
}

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
                    PreviewView(selectedImage: $selectedImage, selectedVideo: $selectedVideo)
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

            Button(AWStrings.save.arabic) {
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
                    if let error = error {
                        print("Error saving: \(error.localizedDescription)")
                        saveSuccess = false
                    } else {
                        saveSuccess = success
                    }
                    showSaveAlert = true
                }
            } else {
                saveSuccess = false
                showSaveAlert = true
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
                .font(.subheadline)
                .foregroundColor(isSelected ? .white : .primary)
                .padding(.vertical, 8)
                .padding(.horizontal, 16)
                .background(isSelected ? Color.blue : Color.gray.opacity(0.2))
                .cornerRadius(20)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Comparison Mode
enum ComparisonMode {
    case beforeAfter
    case sideBySide
}

// MARK: - Preview View
struct PreviewView: View {
    @Binding var selectedImage: UIImage?
    @Binding var selectedVideo: URL?

    var body: some View {
        ZStack {
            if let selectedImage = selectedImage {
                Image(uiImage: selectedImage)
                    .resizable()
                    .scaledToFit()
                    .cornerRadius(12)
            } else if let selectedVideo = selectedVideo {
                VideoPreview(url: selectedVideo)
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
        .background(Color.gray.opacity(0.3))
        .cornerRadius(12)
    }
}

// MARK: - Video Preview
struct VideoPreview: View {
    let url: URL

    var body: some View {
        VStack {
            Image(systemName: "video")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            Text("Video preview")
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                Text(AWStrings.settings.arabic)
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
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
