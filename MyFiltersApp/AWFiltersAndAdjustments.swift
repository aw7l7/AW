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
        .init(id: "original", title: "الأصلي"),
        .init(id: "a100", title: "A100"),
        .init(id: "a110", title: "A110"),
        .init(id: "a200", title: "A200"),
        .init(id: "a210", title: "A210")
    ]
}

struct AWAdjustmentsState: Equatable {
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

        let blend = CIFilter.dissolveTransition()
        blend.inputImage = image
        blend.targetImage = graded
        blend.time = strength
        return blend.outputImage ?? graded
    }

    func applyAdjustments(_ image: CIImage, adj: AWAdjustmentsState) -> CIImage {
        var img = image

        if abs(adj.temperature) > 0.001 {
            let tempFilter = CIFilter.temperatureAndTint()
            tempFilter.inputImage = img
            let kelvin = 6500.0 + (adj.temperature * 2200.0)
            tempFilter.neutral = CIVector(x: CGFloat(kelvin), y: 0)
            img = tempFilter.outputImage ?? img
        }

        if abs(adj.saturation) > 0.001 {
            let cc = CIFilter.colorControls()
            cc.inputImage = img
            cc.saturation = Float(max(0.0, 1.0 + adj.saturation * 0.9))
            img = cc.outputImage ?? img
        }

        if abs(adj.vibrance) > 0.001 {
            let vib = CIFilter.vibrance()
            vib.inputImage = img
            vib.amount = Float(adj.vibrance * 1.2)
            img = vib.outputImage ?? img
        }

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

    @State private var presetId: String = "a110"
    @State private var presetIntensity: Double = 0.75
    @State private var showIntensityBar: Bool = true
    @State private var showAdjustmentsSheet: Bool = false
    @State private var adj = AWAdjustmentsState()
    @State private var savedText: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 10) {
                topBar
                previewBox
                bottomFilterSwipeArea
                if let savedText {
                    Text(savedText)
                        .font(.caption.bold())
                        .foregroundColor(.green)
                }
            }
            .padding(12)
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 25)
                .onEnded { value in
                    if value.translation.height < -40 {
                        showAdjustmentsSheet = true
                    }
                }
        )
        .sheet(isPresented: $showAdjustmentsSheet) {
            adjustmentsDrawerView
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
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

    private var topBar: some View {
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

            Button("التعديلات") {
                showAdjustmentsSheet = true
            }
            .font(.subheadline.bold())
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.15))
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

    private var previewBox: some View {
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

    private var bottomFilterSwipeArea: some View {
        VStack(spacing: 10) {
            Button {
                showAdjustmentsSheet = true
            } label: {
                HStack(spacing: 6) {
                    Capsule()
                        .fill(Color.white.opacity(0.45))
                        .frame(width: 38, height: 4)
                    Text("اسحب للأعلى أو اضغط هنا لفتح التعديلات")
                        .font(.caption2.bold())
                        .foregroundColor(.orange)
                }
                .padding(.top, 2)
            }

            if showIntensityBar && presetId != "original" {
                HStack(spacing: 10) {
                    Text("الشدة")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                    Slider(value: $presetIntensity, in: 0...1) { _ in
                        updatePreview()
                    }
                    .tint(.orange)
                    Text("\(Int(round(presetIntensity * 100)))%")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundColor(.white)
                        .frame(width: 44, alignment: .trailing)
                }
                .padding(.horizontal, 8)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(AWPresetsCatalog.items) { item in
                        let selected = presetId == item.id
                        Button {
                            presetId = item.id
                            if item.id != "original" {
                                showIntensityBar = true
                            } else {
                                showIntensityBar = false
                            }
                            updatePreview()
                        } label: {
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(white: 0.22))
                                    .frame(width: 66, height: 54)
                                    .overlay(
                                        Text(item.title)
                                            .font(.caption2.bold())
                                            .foregroundColor(.white)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(selected ? Color.orange : Color.clear, lineWidth: 2)
                                    )
                                Text(item.title)
                                    .font(.caption.bold())
                                    .foregroundColor(selected ? .orange : .white)
                            }
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
            .frame(height: 84)
        }
        .padding(8)
        .background(Color(white: 0.10))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var adjustmentsDrawerView: some View {
        ZStack {
            Color(white: 0.11).ignoresSafeArea()
            VStack(spacing: 14) {
                HStack {
                    Text("التعديلات")
                        .font(.headline.bold())
                        .foregroundColor(.white)
                    Spacer()
                    Button("إعادة") {
                        adj = AWAdjustmentsState()
                        updatePreview()
                    }
                    .font(.subheadline)
                    .foregroundColor(.orange)

                    Button("تم") {
                        showAdjustmentsSheet = false
                    }
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
                }

                ScrollView {
                    VStack(spacing: 16) {
                        adjSlider("Whites", $adj.whites, -1...1)
                        adjSlider("Blacks", $adj.blacks, -1...1)
                        adjSlider("Saturation", $adj.saturation, -1...1)
                        adjSlider("Vibrance", $adj.vibrance, -1...1)
                        adjSlider("Temperature", $adj.temperature, -1...1)
                    }
                    .padding(.vertical, 6)
                }
            }
            .padding(16)
        }
    }

    private func adjSlider(_ title: String, _ binding: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.white)
                Spacer()
                Text("\(Int(round(binding.wrappedValue * 100)))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(.white.opacity(0.85))
            }
            Slider(value: binding, in: range) { _ in
                updatePreview()
            }
            .tint(.white)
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
