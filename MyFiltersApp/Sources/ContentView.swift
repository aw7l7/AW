import SwiftUI
import PhotosUI
import Photos
import AVFoundation
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers
import Combine

// MARK: - Filter Manager
@MainActor
final class FilterManager: ObservableObject {
    @Published var selectedPresetId: String = "original"
    @Published var intensity: Double = 0.75
    @Published var adjustments = AWAdjustmentsState()

    func reset() {
        selectedPresetId = "original"
        intensity = 0.75
        adjustments = AWAdjustmentsState()
    }
}

// MARK: - Main ContentView (Arabic Classic UI + Smooth Sliders)
struct ContentView: View {
    @EnvironmentObject private var filterManager: FilterManager
    @Environment(\.readingDirection) private var readingDirection

    @State private var photoItem: PhotosPickerItem?
    @State private var videoItem: PhotosPickerItem?

    @State private var originalImage: UIImage?
    @State private var previewImage: UIImage?
    @State private var videoURL: URL?

    @State private var isComparingHold: Bool = false
    @State private var showAdjustmentsSheet: Bool = false
    @State private var showSettingsSheet: Bool = false
    @State private var statusMessage: String?
    @State private var renderTask: Task<Void, Never>?

    private var layoutDirection: LayoutDirection {
        readingDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 10) {
                topActionBar

                previewArea

                bottomFiltersBar

                if let statusMessage {
                    Text(statusMessage)
                        .font(.caption.bold())
                        .foregroundColor(.orange)
                        .lineLimit(2)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .environment(\.layoutDirection, layoutDirection)
        .sheet(isPresented: $showAdjustmentsSheet) {
            adjustmentsDrawer
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSettingsSheet) {
            settingsDrawer
                .presentationDetents([.medium])
        }
        .onChange(of: photoItem) { newItem in
            guard let newItem else { return }
            Task { await loadPhoto(from: newItem) }
        }
        .onChange(of: videoItem) { newItem in
            guard let newItem else { return }
            Task { await loadVideo(from: newItem) }
        }
        .onChange(of: filterManager.selectedPresetId) { _ in
            schedulePreviewRender(fast: false)
        }
        .onChange(of: filterManager.intensity) { _ in
            schedulePreviewRender(fast: true)
        }
        .onChange(of: filterManager.adjustments) { _ in
            schedulePreviewRender(fast: true)
        }
    }

    // MARK: - Top Bar
    private var topActionBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    showSettingsSheet = true
                } label: {
                    Label("الإعدادات", systemImage: "gearshape")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.14))
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                }

                PhotosPicker(selection: $videoItem, matching: .videos) {
                    Text("اختيار فيديو")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(red: 0.10, green: 0.48, blue: 0.28))
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                }

                PhotosPicker(selection: $photoItem, matching: .images) {
                    Text("اختيار صورة")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                }

                Button {
                    filterManager.reset()
                    schedulePreviewRender(fast: false)
                } label: {
                    Text("تراجع")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.12))
                        .foregroundColor(.white.opacity(0.85))
                        .clipShape(Capsule())
                }
            }
        }
    }

    // MARK: - Preview Area
    private var previewArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(white: 0.11))

            if let videoURL {
                VideoPlayer(player: AVPlayer(url: videoURL))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else if let img = (isComparingHold ? originalImage : (previewImage ?? originalImage)) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 36))
                        .foregroundColor(.gray)
                    Text("اختر صورة أو فيديو للبدء")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
            }

            if originalImage != nil && videoURL == nil {
                VStack {
                    Text("اضغط مطولاً للمقارنة")
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.65))
                        .clipShape(Capsule())
                        .padding(.top, 10)
                    Spacer()
                }
            }
        }
        .frame(maxHeight: .infinity)
        .onLongPressGesture(
            minimumDuration: 0.08,
            pressing: { pressing in
                isComparingHold = pressing
            },
            perform: {}
        )
    }

    // MARK: - Bottom Filters & Adjustments Trigger
    private var bottomFiltersBar: some View {
        VStack(spacing: 8) {
            Button {
                showAdjustmentsSheet = true
            } label: {
                HStack(spacing: 6) {
                    Capsule()
                        .fill(Color.white.opacity(0.4))
                        .frame(width: 36, height: 4)
                    Text("التعديلات")
                        .font(.caption.bold())
                        .foregroundColor(.orange)
                }
                .padding(.top, 2)
            }

            if filterManager.selectedPresetId != "original" && originalImage != nil {
                HStack(spacing: 8) {
                    Text("الشدة")
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                    Slider(value: $filterManager.intensity, in: 0...1)
                        .tint(.orange)
                    Text("\(Int(round(filterManager.intensity * 100)))%")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundColor(.white)
                        .frame(width: 40, alignment: .trailing)
                }
                .padding(.horizontal, 6)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(AWPresetsCatalog.items) { preset in
                        let isSelected = filterManager.selectedPresetId == preset.id
                        Button {
                            filterManager.selectedPresetId = preset.id
                            schedulePreviewRender(fast: false)
                        } label: {
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(white: 0.22))
                                    .frame(width: 64, height: 52)
                                    .overlay(
                                        Image(systemName: preset.id == "original" ? "circle.dashed" : "camera.filters")
                                            .foregroundColor(isSelected ? .orange : .white.opacity(0.8))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 2)
                                    )

                                Text(preset.title)
                                    .font(.caption.bold())
                                    .foregroundColor(isSelected ? .orange : .white)
                            }
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
            .frame(height: 82)
        }
        .padding(8)
        .background(Color(white: 0.10))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Adjustments Drawer
    private var adjustmentsDrawer: some View {
        ZStack {
            Color(white: 0.11).ignoresSafeArea()

            VStack(spacing: 14) {
                HStack {
                    Button("إعادة") {
                        filterManager.adjustments = AWAdjustmentsState()
                        schedulePreviewRender(fast: false)
                    }
                    .font(.subheadline.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.14))
                    .foregroundColor(.white)
                    .clipShape(Capsule())

                    Spacer()

                    Text("التعديلات")
                        .font(.headline.bold())
                        .foregroundColor(.white)

                    Spacer()

                    Button("تم") {
                        showAdjustmentsSheet = false
                        schedulePreviewRender(fast: false)
                    }
                    .font(.subheadline.bold())
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.18))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                }

                ScrollView {
                    VStack(spacing: 16) {
                        sliderItem("Whites", $filterManager.adjustments.whites, -1...1)
                        sliderItem("Blacks", $filterManager.adjustments.blacks, -1...1)
                        sliderItem("Saturation", $filterManager.adjustments.saturation, -1...1)
                        sliderItem("Vibrance", $filterManager.adjustments.vibrance, -1...1)
                        sliderItem("Temperature", $filterManager.adjustments.temperature, -1...1)
                    }
                    .padding(.vertical, 6)
                }
            }
            .padding(16)
        }
        .environment(\.layoutDirection, layoutDirection)
    }

    private func sliderItem(_ title: String, _ binding: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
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
            Slider(value: binding, in: range)
                .tint(.white)
        }
    }

    // MARK: - Settings Drawer
    private var settingsDrawer: some View {
        NavigationStack {
            List {
                Section("حفظ الصورة") {
                    Button("حفظ الصورة المعدّلة في الاستوديو") {
                        saveCurrentPhoto()
                    }
                    .disabled(originalImage == nil)
                }
            }
            .navigationTitle("الإعدادات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") { showSettingsSheet = false }
                }
            }
        }
    }

    // MARK: - Media Loading & Smooth Rendering
    private func loadPhoto(from item: PhotosPickerItem) async {
        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let img = UIImage(data: data) {
                videoURL = nil
                originalImage = img
                previewImage = img
                statusMessage = nil
                schedulePreviewRender(fast: false)
            }
        } catch {
            statusMessage = "تعذر تحميل الصورة"
        }
    }

    private func loadVideo(from item: PhotosPickerItem) async {
        do {
            if let movie = try await item.loadTransferable(type: MovieTransferable.self) {
                originalImage = nil
                previewImage = nil
                videoURL = movie.url
                statusMessage = nil
            }
        } catch {
            statusMessage = "تعذر تحميل الفيديو"
        }
    }

    private func schedulePreviewRender(fast: Bool) {
        guard let source = originalImage else { return }
        let presetId = filterManager.selectedPresetId
        let intensity = filterManager.intensity
        let adj = filterManager.adjustments

        renderTask?.cancel()
        renderTask = Task.detached(priority: .userInitiated) {
            if fast {
                try? await Task.sleep(nanoseconds: 25_000_000)
            }
            if Task.isCancelled { return }

            let workingImage = fast ? downsampledImage(source, maxDimension: 1280) : source
            let rendered = AWMediaEngine.shared.renderPhoto(
                workingImage,
                presetId: presetId,
                intensity: intensity,
                adj: adj
            )

            if Task.isCancelled { return }
            await MainActor.run {
                previewImage = rendered
            }
        }
    }

    private nonisolated func downsampledImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let maxSide = max(image.size.width, image.size.height)
        guard maxSide > maxDimension else { return image }
        let scale = maxDimension / maxSide
        let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    private func saveCurrentPhoto() {
        guard let base = originalImage else { return }
        let fullRes = AWMediaEngine.shared.renderPhoto(
            base,
            presetId: filterManager.selectedPresetId,
            intensity: filterManager.intensity,
            adj: filterManager.adjustments
        )
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            Task { @MainActor in
                guard status == .authorized || status == .limited else {
                    statusMessage = "يرجى السماح بالوصول للاستوديو"
                    return
                }
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAsset(from: fullRes)
                }) { ok, _ in
                    Task { @MainActor in
                        statusMessage = ok ? "تم الحفظ في الاستوديو" : "فشل الحفظ"
                    }
                }
            }
        }
    }
}

private struct MovieTransferable: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(received.file.pathExtension.isEmpty ? "mp4" : received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: tempURL)
            return Self(url: tempURL)
        }
    }
}
