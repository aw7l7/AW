import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins
import PhotosUI
import AVFoundation

struct AWFilterPreset: Identifiable, Equatable {
    let id: String
    let title: String
}

enum AWPresetsCatalog {
    static let items: [AWFilterPreset] = [
        .init(id: "original", title: "Original"),
        .init(id: "a100", title: "A100"),
        .init(id: "a110", title: "A110"),
        .init(id: "a200", title: "A200"),
        .init(id: "a210", title: "A210")
    ]
}

final class AWMediaEngine {
    static let shared = AWMediaEngine()
    let context = CIContext(options: [.useSoftwareRenderer: false])

    func applyPreset(_ image: CIImage, presetId: String) -> CIImage {
        var img = image
        switch presetId {
        case "a100":
            if let cc = CIFilter.colorControls() {
                cc.inputImage = img
                cc.saturation = 0.92
                cc.contrast = 1.08
                cc.brightness = 0.01
                img = cc.outputImage ?? img
            }
            if let temp = CIFilter.temperatureAndTint() {
                temp.inputImage = img
                temp.neutral = CIVector(x: 6850, y: 220)
                img = temp.outputImage ?? img
            }
        case "a110":
            if let cc = CIFilter.colorControls() {
                cc.inputImage = img
                cc.saturation = 0.86
                cc.contrast = 1.03
                cc.brightness = 0.02
                img = cc.outputImage ?? img
            }
            if let temp = CIFilter.temperatureAndTint() {
                temp.inputImage = img
                temp.neutral = CIVector(x: 6350, y: 120)
                img = temp.outputImage ?? img
            }
        case "a200":
            if let cc = CIFilter.colorControls() {
                cc.inputImage = img
                cc.saturation = 0.88
                cc.contrast = 1.12
                img = cc.outputImage ?? img
            }
        case "a210":
            if let tone = CIFilter.highlightShadowAdjust() {
                tone.inputImage = img
                tone.highlightAmount = 0.82
                tone.shadowAmount = 0.16
                img = tone.outputImage ?? img
            }
        default:
            break
        }
        return img
    }

    func applyAdjustments(
        _ image: CIImage,
        brightness: Double,
        contrast: Double,
        clarity: Double,
        sharpness: Double,
        highlights: Double,
        shadows: Double
    ) -> CIImage {
        var img = image

        if abs(brightness) > 0.001 || abs(contrast) > 0.001 {
            if let cc = CIFilter.colorControls() {
                cc.inputImage = img
                cc.brightness = Float(brightness * 0.25)
                cc.contrast = Float(1.0 + contrast * 0.6)
                img = cc.outputImage ?? img
            }
        }

        if abs(highlights) > 0.001 || abs(shadows) > 0.001 {
            if let hs = CIFilter.highlightShadowAdjust() {
                hs.inputImage = img
                hs.highlightAmount = Float(max(0.0, min(1.5, 1.0 - highlights * 0.5)))
                hs.shadowAmount = Float(max(0.0, min(1.5, shadows * 0.7)))
                img = hs.outputImage ?? img
            }
        }

        if abs(clarity) > 0.001 {
            if let unsharp = CIFilter.unsharpMask() {
                unsharp.inputImage = img
                unsharp.radius = 8.0
                unsharp.intensity = Float(max(0.0, clarity * 1.1))
                img = unsharp.outputImage ?? img
            }
        }

        if sharpness > 0.001 {
            if let sharp = CIFilter.sharpenLuminance() {
                sharp.inputImage = img
                sharp.sharpness = Float(sharpness * 1.4)
                img = sharp.outputImage ?? img
            }
        }

        return img
    }

    func renderPhoto(
        _ uiImage: UIImage,
        presetId: String,
        brightness: Double,
        contrast: Double,
        clarity: Double,
        sharpness: Double,
        highlights: Double,
        shadows: Double
    ) -> UIImage {
        guard var ci = CIImage(image: uiImage) else { return uiImage }
        ci = applyPreset(ci, presetId: presetId)
        ci = applyAdjustments(
            ci,
            brightness: brightness,
            contrast: contrast,
            clarity: clarity,
            sharpness: sharpness,
            highlights: highlights,
            shadows: shadows
        )
        let rect = ci.extent.isInfinite ? CGRect(origin: .zero, size: uiImage.size) : ci.extent
        guard let cg = context.createCGImage(ci, from: rect) else { return uiImage }
        return UIImage(cgImage: cg)
    }
}

struct AWEditorScreen: View {
    @State private var photoItem: PhotosPickerItem?
    @State private var baseImage: UIImage?
    @State private var shownImage: UIImage?
    @State private var presetId: String = "a100"
    @State private var tab: Int = 0
    @State private var brightness: Double = 0
    @State private var contrast: Double = 0
    @State private var clarity: Double = 0
    @State private var sharpness: Double = 0
    @State private var highlights: Double = 0
    @State private var shadows: Double = 0
    @State private var savedText: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 10) {
                HStack {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Text("اختيار صورة")
                            .bold()
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                    }
                    Spacer()
                    Button("حفظ") {
                        savePhoto()
                    }
                    .bold()
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.pink)
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color(white: 0.12))
                    if let img = shownImage ?? baseImage {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        Text("اختر صورة للبدء")
                            .foregroundColor(.gray)
                    }
                }
                .frame(maxHeight: .infinity)

                if tab == 0 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(AWPresetsCatalog.items) { item in
                                Button {
                                    presetId = item.id
                                    updatePreview()
                                } label: {
                                    Text(item.title)
                                        .bold()
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .background(presetId == item.id ? Color.pink : Color(white: 0.18))
                                        .foregroundColor(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                            }
                        }
                    }
                    .frame(height: 60)
                } else {
                    VStack(spacing: 6) {
                        sliderLine("Brightness", $brightness, -1...1)
                        sliderLine("Contrast", $contrast, -1...1)
                        sliderLine("Clarity", $clarity, 0...1)
                        sliderLine("Sharpness", $sharpness, 0...1)
                        sliderLine("Highlights", $highlights, -1...1)
                        sliderLine("Shadows", $shadows, -1...1)
                    }
                    .padding(10)
                    .background(Color(white: 0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Picker("", selection: $tab) {
                    Text("الفلاتر").tag(0)
                    Text("الحدة والتعديلات").tag(1)
                }
                .pickerStyle(.segmented)

                if let savedText {
                    Text(savedText)
                        .font(.caption.bold())
                        .foregroundColor(.green)
                }
            }
            .padding(12)
        }
        .onChange(of: photoItem) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    await MainActor.run {
                        baseImage = img
                        updatePreview()
                    }
                }
            }
        }
    }

    private func sliderLine(_ label: String, _ val: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(.white)
                .frame(width: 82, alignment: .leading)
            Slider(value: val, in: range) { _ in
                updatePreview()
            }
            .tint(.pink)
        }
    }

    private func updatePreview() {
        guard let baseImage else { return }
        let p = presetId
        let b = brightness
        let c = contrast
        let cl = clarity
        let sh = sharpness
        let hi = highlights
        let shd = shadows
        Task.detached(priority: .userInitiated) {
            let out = AWMediaEngine.shared.renderPhoto(
                baseImage,
                presetId: p,
                brightness: b,
                contrast: c,
                clarity: cl,
                sharpness: sh,
                highlights: hi,
                shadows: shd
            )
            await MainActor.run {
                shownImage = out
            }
        }
    }

    private func savePhoto() {
        guard let img = shownImage ?? baseImage else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                Task { @MainActor in savedText = "يرجى السماح بالوصول للاستوديو" }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: img)
            }) { ok, _ in
                Task { @MainActor in
                    savedText = ok ? "تم الحفظ في الاستوديو" : "فشل الحفظ"
                }
            }
        }
    }
}
