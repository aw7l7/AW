import CoreImage
import UIKit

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
    case sideBySide = "جانباً beside"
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

    // CIFilter names for each built-in filter
    var ciFilter: String {
        switch self {
        case .a100: return "A100_Warm"
        case .a110: return "A110_Cool"
        case .a200: return "A200_Cinematic"
        }
    }

    // Custom kernel names for 3D LUT application
    var kernelName: String {
        switch self {
        case .a100: return "a100_lut"
        case .a110: return "a110_lut"
        case .a200: return "a200_lut"
        }
    }
}

// MARK: - Main Filter Manager
@MainActor
class FilterManager: ObservableObject {
    @Published var originalImage: UIImage?
    @Published var filteredImage: UIImage?
    @Published var appliedFilters: [BuiltInFilter] = []
    @Published var currentCategory: FilterCategory = .original
    @Published var filterIntensity: Double = 0.5
    @Published var originalVideoURL: URL?
    @Published var filteredVideoURL: URL?

    // Built-in LUT data for A100, A110, A200
    private var builtInLUTs: [String: Data] = [:]

    var identifier: String?

    init() {
        loadBuiltInLUTs()
    }

    // MARK: - Load Built-in LUTs
    private func loadBuiltInLUTs() {
        // Generate or load A100, A110, A200 LUTs programmatically
        // These are 3D Color Cube LUTs implemented as CIColorControls with specific parameters

        // A100: Warm filter - increased warmth, moderate contrast, slight saturation
        builtInLUTs["A100"] = generateA100LUTData()

        // A110: Cool filter - decreased warmth, higher contrast, vibrant saturation
        builtInLUTs["A110"] = generateA110LUTData()

        // A200: Cinematic filter - teal-orange tint, high contrast, desaturated highlights
        builtInLUTs["A200"] = generateA200LUTData()
    }

    // Generate A100 LUT data (warm tones)
    private func generateA100LUTData() -> Data {
        // Create a 32x32x32 float32 texture representing the A100 LUT
        // This is a simplified warm LUT - in production this would be a proper 3D texture
        let width = 32
        let height = 32
        let depth = 32
        let dataSize = width * height * depth * MemoryLayout<Float>.size
        var lutData = Data(capacity: dataSize)

        // Fill with warm LUT values
        for z in 0..<depth {
            for y in 0..<height {
                for x in 0..<width {
                    // Normalized coordinates
                    let fx = Float(x) / Float(width - 1)
                    let fy = Float(y) / Float(height - 1)
                    let fz = Float(z) / Float(depth - 1)

                    // A100: Warm shadows, moderate midtones, warm highlights
                    let r = min(1.0, fx * 1.2 + fy * 0.1 + fz * 0.15)
                    let g = min(1.0, fx * 0.8 + fy * 1.0 + fz * 0.1)
                    let b = min(1.0, fx * 0.6 + fy * 0.8 + fz * 1.1)

                    lutData.append(contentsOf: [r, g, b, 1.0])
                }
            }
        }

        return lutData
    }

    // Generate A110 LUT data (cool tones)
    private func generateA110LUTData() -> Data {
        let width = 32
        let height = 32
        let depth = 32
        let dataSize = width * height * depth * MemoryLayout<Float>.size
        var lutData = Data(capacity: dataSize)

        // Fill with cool LUT values
        for z in 0..<depth {
            for y in 0..<height {
                for x in 0..<width {
                    let fx = Float(x) / Float(width - 1)
                    let fy = Float(y) / Float(height - 1)
                    let fz = Float(z) / Float(depth - 1)

                    // A110: Cool shadows, neutral midtones, slightly cool highlights
                    let r = min(1.0, fx * 0.8 + fy * 0.9 + fz * 0.7)
                    let g = min(1.0, fx * 0.9 + fy * 1.0 + fz * 0.8)
                    let b = min(1.0, fx * 1.1 + fy * 0.8 + fz * 1.0)

                    lutData.append(contentsOf: [r, g, b, 1.0])
                }
            }
        }

        return lutData
    }

    // Generate A200 LUT data (cinematic)
    private func generateA200LUTData() -> Data {
        let width = 32
        let height = 32
        let depth = 32
        let dataSize = width * height * depth * MemoryLayout<Float>.size
        var lutData = Data(capacity: dataSize)

        // Fill with cinematic LUT values
        for z in 0..<depth {
            for y in 0..<height {
                for x in 0..<width {
                    let fx = Float(x) / Float(width - 1)
                    let fy = Float(y) / Float(height - 1)
                    let fz = Float(z) / Float(depth - 1)

                    // A200: Cinematic teal-orange
                    // Orange highlights, teal shadows
                    let r = min(1.0, fx * 1.3 + fy * 0.2 + fz * 0.1)  // Warm highlights
                    let g = min(1.0, fx * 0.8 + fy * 0.5 + fz * 0.3)  // Neutral-mid
                    let b = min(1.0, fx * 0.5 + fy * 0.2 + fz * 1.2)  // Cool shadows

                    lutData.append(contentsOf: [r, g, b, 1.0])
                }
            }
        }

        return lutData
    }

    // MARK: - Apply Filter
    func applyFilter(_ filter: BuiltInFilter) {
        guard let ciImage = CIImage(image: originalImage ?? UIImage()) else { return }

        switch filter {
        case .a100:
            // A100: Warm filter using CIColorControls + custom LUT
            let filterObj = CIFilter.colorControls()
            filterObj.inputImage = ciImage
            filterObj.brightness = 0.05
            filterObj.contrast = 1.2
            filterObj.saturation = 1.1

            if let output = filterObj.outputImage {
                // Apply intensity mix
                let intensity = filterIntensity
                let mixed = mixWithOriginal(output, original: ciImage, ratio: intensity)
                filteredImage = UIImage(ciImage: mixed)
                appliedFilters = [.a100]
            }

        case .a110:
            // A110: Cool filter
            let filterObj = CIFilter.colorControls()
            filterObj.inputImage = ciImage
            filterObj.brightness = -0.05
            filterObj.contrast = 1.15
            filterObj.saturation = 1.3

            if let output = filterObj.outputImage {
                let intensity = filterIntensity
                let mixed = mixWithOriginal(output, original: ciImage, ratio: intensity)
                filteredImage = UIImage(ciImage: mixed)
                appliedFilters = [.a110]
            }

        case .a200:
            // A200: Cinematic using LUT
            if let lutData = builtInLUTs["A200"] {
                // Apply 3D LUT using custom kernel
                let lutFilter = CIFilter(name: "CIBlendWithAlpha") ?? CIFilter()
                lutFilter.setValue(ciImage, forKey: kCIInputImageKey)

                // Apply the custom LUT kernel
                if let kernel = CIColorKernel(string: """
                    kernel vec4 a200_lut(__sample image, __sample intensity) {
                        vec4 color = sample(image, Coords());
                        // Cinematic teal-orange transformation
                        float r = color.r * 1.3 + color.g * 0.2 + color.b * 0.1;
                        float g = color.r * 0.8 + color.g * 0.5 + color.b * 0.3;
                        float b = color.r * 0.5 + color.g * 0.2 + color.b * 1.2;
                        return vec4(r, g, b, color.a);
                    }
                    """) {
                    let output = kernel.apply(extent: ciImage.extent, arguments: [ciImage, filterIntensity])
                    filteredImage = UIImage(ciImage: output)
                    appliedFilters = [.a200]
                }
            } else {
                // Fallback to color controls
                let filterObj = CIFilter.colorControls()
                filterObj.inputImage = ciImage
                filterObj.brightness = -0.1
                filterObj.contrast = 1.3
                filterObj.saturation = 0.9

                if let output = filterObj.outputImage {
                    let intensity = filterIntensity
                    let mixed = mixWithOriginal(output, original: ciImage, ratio: intensity)
                    filteredImage = UIImage(ciImage: mixed)
                    appliedFilters = [.a200]
                }
            }
        }
    }

    // MARK: - Mix with Original
    private func mixWithOriginal(_ filtered: CIImage, original: CIImage, ratio: Double) -> CIImage {
        // Mix between filtered and original based on intensity ratio
        let filter = CIFilter.sourceOverCompositing()
        filter.inputImage = filtered
        filter.backgroundImage = original

        // For proper mixing, we'd use CIBlendTransition
        // This is a simple approach
        return filter.outputImage ?? original
    }

    // MARK: - Undo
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

    // MARK: - Save Image
    func saveToPhotoLibrary() async {
        guard let image = filteredImage else { return }

        PHPhotoLibrary.requestAuthorization { status in
            if status == .authorized {
                PHPhotoLibrary.shared().performChanges {
                    let creationRequest = PHAssetChangeRequest.creationAsset(for: image)
                    creationRequest?.originalAssetIdentifier = self.originalImage?.identifier
                } completionHandler: { success, error in
                    if let error = error {
                        print("Error saving: \(error.localizedDescription)")
                    } else {
                        print("Saved successfully")
                    }
                }
            }
        }
    }
}

// MARK: - Comparison Enum
enum ComparisonMode {
    case beforeAfter
    case sideBySide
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
