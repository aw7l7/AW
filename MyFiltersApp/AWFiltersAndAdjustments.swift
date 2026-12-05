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

struct AWAdjustmentsState: Equatable {
    var brightness: Double = 0
    var contrast: Double = 0
    var clarity: Double = 0
    var sharpness: Double = 0
    var highlightsAmount: Double = 0
    var highlightsColor: Double = 0
    var shadowsAmount: Double = 0
    var shadowsColor: Double = 0
    var whites: Double = 0
    var blacks: Double = 0
    var saturation: Double = 0
    var vibrance: Double = 0
    var temperature: Double = 0
}

final class AWMediaEngine {
    static let shared = AWMediaEngine()
    let context = CIContext(options: [.useSoftwareRenderer: false])

    func applyPreset(_ image: CIImage, presetId: String, intensity: Double) -> CIImage {
        let strength = Float(max(0.0, min(1.0, intensity)))
        guard presetId != "original", strength > 0.001 else { return image }

        var graded = image
        switch presetId {
        case "a100":
            let cc = CIFilter.colorControls()
            cc.inputImage = graded
            cc.saturation = 0.92
            cc.contrast = 1.08
            cc.brightness = 0.01
            graded = cc.outputImage ?? graded

            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = graded
            temp.neutral = CIVector(x: 6850, y: 220)
            graded = temp.outputImage ?? graded

        case "a110":
            let cc = CIFilter.colorControls()
            cc.inputImage = graded
            cc.saturation = 0.86
            cc.contrast = 1.03
            cc.brightness = 0.02
            graded = cc.outputImage ?? graded

            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = graded
            temp.neutral = CIVector(x: 6350, y: 120)
            graded = temp.outputImage ?? graded

        case "a200":
            let cc = CIFilter.colorControls()
            cc.inputImage = graded
            cc.saturation = 0.88
            cc.contrast = 1.12
            graded = cc.outputImage ?? graded

        case "a210":
            let tone = CIFilter.highlightShadowAdjust()
            tone.inputImage = graded
            tone.highlightAmount = 0.82
            tone.shadowAmount = 0.16
            graded = tone.outputImage ?? graded

        default:
            return image
        }

        if strength >= 0.999 {
            return graded
        }

        // مزج الفلتر حسب النسبة المحددة من 0 إلى 1
        let blend = CIFilter.dissolveTransition()
        blend.inputImage = image
        blend.targetImage = graded
        blend.time = strength
        return blend.outputImage ?? graded
    }

    func applyAdjustments(_ image: CIImage, adj: AWAdjustmentsState) -> CIImage {
        var img = image

        // Temperature (White Balance)
        if abs(adj.temperature) > 0.001 {
            let tempFilter = CIFilter.temperatureAndTint()
            tempFilter.inputImage = img
            let kelvin = 6500.0 + (adj.temperature * 2200.0)
            tempFilter.neutral = CIVector(x: CGFloat(kelvin), y: 0)
            img = tempFilter.outputImage ?? img
        }

        // Brightness, Contrast, Saturation
        if abs(adj.brightness) > 0.001 || abs(adj.contrast) > 0.001 || abs(adj.saturation) > 0.001 {
            let cc = CIFilter.colorControls()
            cc.inputImage = img
            cc.brightness = Float(adj.brightness * 0.25)
            cc.contrast = Float(max(0.25, 1.0 + adj.contrast * 0.6))
            cc.saturation = Float(max(0.0, 1.0 + adj.saturation * 0.9))
            img = cc.outputImage ?? img
        }

        // Vibrance
        if abs(adj.vibrance) > 0.001 {
            let vib = CIFilter.vibrance()
            vib.inputImage = img
            vib.amount = Float(adj.vibrance * 1.2)
            img = vib.outputImage ?? img
        }

        // Highlights & Shadows
        if abs(adj.highlightsAmount) > 0.001 || abs(adj.shadowsAmount) > 0.001 {
            let hs = CIFilter.highlightShadowAdjust()
            hs.inputImage = img
            hs.highlightAmount = Float(max(0.0, min(1.5, 1.0 - adj.highlightsAmount * 0.5)))
            hs.shadowAmount = Float(max(0.0, min(1.5, adj.shadowsAmount * 0.7)))
            img = hs.outputImage ?? img
        }

        // Whites & Blacks (عبر Tone Curve)
        if abs(adj.whites) > 0.001 || abs(adj.blacks) > 0.001 {
            let curve = CIFilter.toneCurve()
            curve.inputImage = img
            let blackY = CGFloat(max(0.0, min(0.25, adj.blacks * 0.12)))
            let whiteY = CGFloat(max(0.75, min(1.0, 1.0 + adj.whites * 0.12)))
            curve.point0 = CGPoint(x: 0.0, y: blackY)
            curve.point1 = CGPoint(x: 0.25, y: 0.25)
            curve.point2 = CGPoint(x: 0.5, y: 0.5)
            curve.point3 = CGPoint(x: 0.75, y: 0.75)
            curve.point4 = CGPoint(x: 1.0, y: whiteY)
            img = curve.outputImage ?? img
        }

        // لمسة لونية خفيفة لـ Highlights Color و Shadows Color
        let colorTintStrength = abs(adj.highlightsColor) + abs(adj.shadowsColor)
        if colorTintStrength > 0.001 {
            let tint = CIFilter.temperatureAndTint()
            tint.inputImage = img
            let tintShift = (adj.highlightsColor - adj.shadowsColor) * 180.0
            tint.neutral = CIVector(x: 6500.0, y: CGFloat(tintShift))
            img = tint.outputImage ?? img
        }

        // Clarity (Unsharp Mask واسع)
        if abs(adj.clarity) > 0.001 {
            let unsharp = CIFilter.unsharpMask()
            unsharp.inputImage = img
            unsharp.radius = 8.0
            unsharp.intensity = Float(max(0.0, adj.clarity * 1.1))
            img = unsharp.outputImage ?? img
        }

        // Sharpness (الحدة)
        if adj.sharpness > 0.001 {
            let sharp = CIFilter.sharpenLuminance()
            sharp.inputImage = img
            sharp.sharpness = Float(adj.sharpness * 1.4)
            img = sharp.outputImage ?? img
        }

        return img
    }

    func renderPhoto(
        _ uiImage: UIImage,
        presetId: String,
        intensity: Double,
        adj: AWAdjustmentsState
    ) -> UIImage {
        guard var ci = CIImage(image: uiImage) else { return uiImage }
        ci = applyPreset(ci, presetId: presetId, intensity: intensity)
        ci = applyAdjustments(ci, adj: adj)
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
    @State private var presetIntensity: Double = 1.0
    @State private var showIntensityBar: Bool = true

    // 0 = الفلاتر، 1 = التعديلات (خيار مستقل)
    @State private var tab: Int = 0
    @State private var adj = AWAdjustmentsState()
    @State private var savedText: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 10) {
                topActionBar
                previewArea

                if tab == 0 {
                    filtersSection
                } else {
                    adjustmentsSection
                }

                modePicker
                statusFooter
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

    private var topActionBar: some View {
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

            Button("إعادة") {
                adj = AWAdjustmentsState()
                presetIntensity = 1.0
                presetId = "original"
                updatePreview()
            }
            .font(.subheadline.bold())
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.14))
            .foregroundColor(.white)
            .clipShape(Capsule())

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
    }

    private var previewArea: some View {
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
    }

    private var filtersSection: some View {
        VStack(spacing: 8) {
            if showIntensityBar && presetId != "original" {
                HStack(spacing: 10) {
                    Text("نسبة الفلتر")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                    Slider(value: $presetIntensity, in: 0...1) { _ in
                        updatePreview()
                    }
                    .tint(.pink)
                    Text("\(Int(round(presetIntensity * 100)))%")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundColor(.pink)
                        .frame(width: 44, alignment: .trailing)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(white: 0.14))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(AWPresetsCatalog.items) { item in
                        Button {
                            presetId = item.id
                            if item.id != "original" {
                                presetIntensity = 1.0
                                showIntensityBar = true
                            } else {
                                showIntensityBar = false
                            }
                            updatePreview()
                        } label: {
                            VStack(spacing: 4) {
                                Text(item.title)
                                    .bold()
                                if presetId == item.id && item.id != "original" {
                                    Text("\(Int(round(presetIntensity * 100)))%")
                                        .font(.caption2.bold())
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(presetId == item.id ? Color.pink : Color(white: 0.18))
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
            }
            .frame(height: 58)
        }
    }

    private var adjustmentsSection: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(spacing: 8) {
                sliderLine("Brightness", $adj.brightness, -1...1)
                sliderLine("Contrast", $adj.contrast, -1...1)
                sliderLine("Clarity", $adj.clarity, 0...1)
                sliderLine("Sharpness", $adj.sharpness, 0...1)

                Divider().background(Color.white.opacity(0.2))
                Text("Highlights").font(.caption.bold()).foregroundColor(.pink).frame(maxWidth: .infinity, alignment: .leading)
                sliderLine("Amount", $adj.highlightsAmount, -1...1)
                sliderLine("Color", $adj.highlightsColor, -1...1)

                Divider().background(Color.white.opacity(0.2))
                Text("Shadows").font(.caption.bold()).foregroundColor(.pink).frame(maxWidth: .infinity, alignment: .leading)
                sliderLine("Amount", $adj.shadowsAmount, -1...1)
                sliderLine("Color", $adj.shadowsColor, -1...1)

                Divider().background(Color.white.opacity(0.2))
                sliderLine("Whites", $adj.whites, -1...1)
                sliderLine("Blacks", $adj.blacks, -1...1)
                sliderLine("Saturation", $adj.saturation, -1...1)
                sliderLine("Vibrance", $adj.vibrance, -1...1)
                sliderLine("Temperature", $adj.temperature, -1...1)
            }
            .padding(10)
        }
        .frame(height: 215)
        .background(Color(white: 0.12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var modePicker: some View {
        Picker("", selection: $tab) {
            Text("الفلاتر").tag(0)
            Text("التعديلات").tag(1)
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder
    private var statusFooter: some View {
        if let savedText {
            Text(savedText)
                .font(.caption.bold())
                .foregroundColor(.green)
        }
    }

    private func sliderLine(_ label: String, _ val: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(.white)
                .frame(width: 84, alignment: .leading)
            Slider(value: val, in: range) { _ in
                updatePreview()
            }
            .tint(.pink)
            Text(String(format: "%.2f", val.wrappedValue))
                .font(.caption2.monospacedDigit())
                .foregroundColor(.gray)
                .frame(width: 42, alignment: .trailing)
        }
    }

    private func updatePreview() {
        guard let baseImage else { return }
        let p = presetId
        let intensity = presetIntensity
        let currentAdj = adj
        Task.detached(priority: .userInitiated) {
            let out = AWMediaEngine.shared.renderPhoto(
                baseImage,
                presetId: p,
                intensity: intensity,
                adj: currentAdj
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
