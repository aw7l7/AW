import SwiftUI
import Photos
import AVFoundation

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

// MARK: - Filter Models
enum FilterCategory: String, CaseIterable, Identifiable {
    case original = "أصلي"
    case darkroom = "دارك روم"
    case cinematic = "سينمائي"

    var id: String { rawValue }

    var arabic: String {
        switch self {
        case .original: return "أصلي"
        case .darkroom: return "دارك روم"
        case .cinematic: return "سينمائي"
        }
    }
}

enum BuiltInFilter: String, CaseIterable, Identifiable {
    case a100 = "A100"
    case a110 = "A110"
    case a200 = "A200"

    var id: String { rawValue }

    var arabic: String {
        switch self {
        case .a100: return "A100"
        case .a110: return "A110"
        case .a200: return "A200"
        }
    }

    var ciFilterName: String {
        switch self {
        case .a100: return "CIColorControls"
        case .a110: return "CIColorControls"
        case .a200: return "CIColorControls"
        }
    }
}

// MARK: - Main Content View
struct ContentView: View {
    @Environment(\.readingDirection) var readingDirection
    @EnvironmentObject var filterManager: FilterManager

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
            ZStack(readingDirection: readingDirection) {
                Color.black.ignoresSafeArea()

                VStack(readingDirection: readingDirection, spacing: 0) {
                    // MARK: - Top Toolbar
                    topToolbar
                        .padding(.horizontal)
                        .padding(.top, UIApplication.shared.windows.first?.safeAreaInsets.top ?? 0)

                    // MARK: - Image/Video Preview
                    PreviewView(selectedImage: $selectedImage, selectedVideo: $selectedVideo)
                        .frame(maxHeight: UIApplication.shared.windows.first?.bounds.size.height / 1.5 ?? 300)
                        .padding()

                    // MARK: - Bottom Filter Category Bar
                    filterCategoryBar
                        .padding(.horizontal)
                        .padding(.vertical, 8)
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(.hidden, for: .navigationBar)
                .confirmationDialog("المقارنة", isPresented: $showComparison) {
                    Button("قبل/بعد") { comparisonMode = .beforeAfter }
                    Button("جانباً بجانب") { comparisonMode = .sideBySide }
                    Button("إلغاء") { }
                } message: {
                    Text("اختر نمط المقارنة")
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
                        .environment(\.layoutDirection, readingDirection == .rightToLeft ? .rightToLeft : .leftToRight)
                }
                .alert("تم الحفظ", isPresented: $showSaveAlert) {
                    Button("موافق", role: .cancel) { }
                } message: {
                    if saveSuccess {
                        Text("Saved successfully")
                    } else {
                        Text(errorSaving)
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
        .environmentObject(FilterManager())
    }

    // MARK: - Top Toolbar
    private var topToolbar: some View {
        HStack(readingDirection: readingDirection, spacing: 12) {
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
        HStack(readingDirection: readingDirection, spacing: 4) {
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
        guard let image = filterManager.filteredImage else { return }

        PHPhotoLibrary.requestAuthorization { status in
            if status == .authorized {
                PHPhotoLibrary.shared().performChanges {
                    let creationRequest = PHAssetChangeRequest.creationAsset(for: image)
                    creationRequest?.originalAssetIdentifier = filterManager.originalImage?.identifier
                } completionHandler: { success, error in
                    if let error = error {
                        print("Error saving: \(error.localizedDescription)")
                        saveSuccess = false
                    } else {
                        saveSuccess = true
                    }
                    showSaveAlert = true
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
    @Published var originalImage: UIImage?
    @Published var originalVideoURL: URL?
    @Published var filteredVideoURL: URL?

    var identifier: String?

    func applyFilter(_ filter: BuiltInFilter) {
        guard let ciImage = CIImage(image: originalImage ?? UIImage()) else { return }

        let intensity: Double = 0.7

        switch filter {
        case .a100:
            // A100 filter - warm tones with moderate contrast
            let filter = CIFilter.colorControls()
            filter.inputImage = ciImage
            filter.brightness = 0.05
            filter.contrast = 1.2
            filter.saturation = 1.1

            if let output = filter.outputImage {
                filteredImage = UIImage(ciImage: output)
                appliedFilters = [.a100]
            }

        case .a110:
            // A110 filter - cool tones with vibrant saturation
            let filter = CIFilter.colorControls()
            filter.inputImage = ciImage
            filter.brightness = -0.05
            filter.contrast = 1.15
            filter.saturation = 1.3

            if let output = filter.outputImage {
                filteredImage = UIImage(ciImage: output)
                appliedFilters = [.a110]
            }

        case .a200:
            // A200 filter - cinematic teal-orange tint
            let filter = CIFilter.colorControls()
            filter.inputImage = ciImage
            filter.brightness = -0.1
            filter.contrast = 1.3
            filter.saturation = 0.9

            // Add a tint filter for cinematic look
            let tintFilter = CIFilter.colorMonochrome()
            tintFilter.inputImage = output ?? ciImage
            tintFilter.color = CIColor(red: 0, green: 0, blue: 0.5)

            if let output = filter.outputImage {
                filteredImage = UIImage(ciImage: output)
                appliedFilters = [.a200]
            }
        }
    }

    func undo() {
        if appliedFilters.isEmpty {
            filteredImage = originalImage
        } else {
            let lastFilter = appliedFilters.removeLast()
            applyFilter(BuiltInFilter(rawValue: lastFilter.rawValue) ?? .a100)
        }
    }
}

// MARK: - Filter Category Button
struct FilterCategoryButton: View {
    let category: FilterCategory
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.readingDirection) var readingDirection

    var body: some View {
        Button(action: action) {
            Text(category.arabic)
                .font(.subheadline)
                .foregroundColor(isSelected ? .white : .primary)
                .padding(.vertical, 8)
                .padding(.horizontal, 16)
                .background(isSelected ? Color.blue : Color.gray.opacity(0.2))
                .cornerRadius(20)
                .readingDirection(readingDirection)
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
    @Environment(\.readingDirection) var readingDirection

    var body: some View {
        ZStack {
            if let selectedImage = selectedImage {
                Image(uiImage: selectedImage)
                    .resizable()
                    .scaledToFit()
                    .readingDirection(readingDirection)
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
    @Environment(\.readingDirection) var readingDirection

    var body: some View {
        // Placeholder for video preview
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
                    self?.selectedImage = image
                    self?.originalImage = image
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
    @Environment(\.readingDirection) var readingDirection

    var body: some View {
        NavigationView {
            VStack(readingDirection: readingDirection, spacing: 20) {
                Text("الإعدادات")
                    .font(.title)
                    .foregroundColor(.white)
                    .readingDirection(readingDirection)
                    .padding()

                // Filter intensity slider
                VStack(readingDirection: readingDirection, spacing: 8) {
                    HStack(readingDirection: readingDirection, spacing: 8) {
                        Text("0%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Slider(value: $filterManager.filterIntensity, in: 0...1, step: 0.01)
                            .accentColor(.yellow)
                        Text("100%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .readingDirection(readingDirection)

                    Text("\(Int(filterManager.filterIntensity * 100))%")
                        .font(.headline)
                        .foregroundColor(.white)
                }

                // Preset filters section
                VStack(readingDirection: readingDirection, spacing: 12) {
                    Text("الفلاتر المحفوظة")
                        .font(.headline)
                        .foregroundColor(.white)
                        .readingDirection(readingDirection)

                    HStack(readingDirection: readingDirection, spacing: 8) {
                        ForEach(BuiltInFilter.allCases) { filter in
                            Button(action: {
                                filterManager.applyFilter(filter)
                            }) {
                                HStack(readingDirection: readingDirection, spacing: 8) {
                                    Image(systemName: "\(filter.rawValue).circle")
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
                HStack(readingDirection: readingDirection) {
                    Spacer()
                    Text("صُنع بحُب احمد السهلي")
                        .font(.footnote)
                        .foregroundColor(.gray)
                        .readingDirection(.rightToLeft)
                }
                .padding()
            }
            .background(Color.black.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}