import SwiftUI
import Photos

// MARK: - Comparison Mode
enum ComparisonMode {
    case beforeAfter
    case sideBySide
}

// MARK: - Comparison View
struct ComparisonView: View {
    let original: UIImage
    let filtered: UIImage
    let mode: ComparisonMode
    @Environment(\.dismiss) private var dismiss
    @Environment(\.readingDirection) var readingDirection

    private var layoutDirection: LayoutDirection {
        readingDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }

    var body: some View {
        VStack(spacing: 0) {
            // Comparison header
            HStack(spacing: 8) {
                Text(AWStrings.originalFilter.rawValue)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Text(AWStrings.filtered.rawValue)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(8)
            .background(Color.gray.opacity(0.2))

            // Comparison content
            switch mode {
            case .beforeAfter:
                beforeAfterComparison
            case .sideBySide:
                sideBySideComparison
            }
        }
        .environment(\.layoutDirection, layoutDirection)
        .navigationTitle("المقارنة")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.cancellationAction, for: .navigationBar) {
            Button("إغلاق") { dismiss() }
        }
    }

    // MARK: - Before/After Comparison with Slider
    private var beforeAfterComparison: some View {
        ZStack(alignment: .leading) {
            // Original on the left
            Image(uiImage: original)
                .resizable()
                .scaledToFill()
                .frame(width: comparisonWidth)
                .clipped()

            // Filtered on the right
            Image(uiImage: filtered)
                .resizable()
                .scaledToFill()
                .frame(width: comparisonWidth)
                .clipped()

            // Drag handle/marker
            Circle()
                .fill(.white)
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: "arrow.left.right.arrow")
                        .foregroundColor(.black)
                        .font(.system(size: 14, weight: .bold))
                )
                .padding(.vertical, 40)
                .gesture(
                    DragGesture(coordinateSpace: .global)
                        .onChanged { value in
                            let newPosition = value.translation.x
                            _ = min(max(newPosition / comparisonWidth, -1), 1)
                        }
                )
        }
        .frame(height: 300)
        .clipped()
        .overlay(
            VStack(spacing: 4) {
                HStack {
                    Text("أصلي")
                        .font(.caption)
                        .foregroundColor(.white)
                    Spacer()
                    Text("معالج")
                        .font(.caption)
                        .foregroundColor(.white)
                }
                .padding(8)
                .background(.ultraThinMaterial)

                Spacer()
            }
        )
    }

    // MARK: - Side by Side Comparison
    private var sideBySideComparison: some View {
        HStack(spacing: 0) {
            // Original
            Image(uiImage: original)
                .resizable()
                .scaledToFill()
                .frame(width: UIScreen.main.bounds.width / 2)
                .clipped()

            // Filtered
            Image(uiImage: filtered)
                .resizable()
                .scaledToFill()
                .frame(width: UIScreen.main.bounds.width / 2)
                .clipped()
        }
        .frame(height: 300)
    }

    // MARK: - Comparison Width
    private var comparisonWidth: CGFloat {
        (UIScreen.main.bounds.width - 40) / 2
    }
}

// MARK: - Filter Intensity View
struct FilterIntensityView: View {
    @Binding var intensity: Double
    @Environment(\.readingDirection) var readingDirection

    private var layoutDirection: LayoutDirection {
        readingDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                Text("0%")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Slider(value: $intensity, in: 0...1, step: 0.01)
                    .accentColor(.yellow)
                Text("100%")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Text("\(Int(intensity * 100))%")
                .font(.headline)
                .foregroundColor(.white)
        }
        .environment(\.layoutDirection, layoutDirection)
        .padding()
        .background(Color.gray.opacity(0.3))
        .cornerRadius(12)
    }
}
