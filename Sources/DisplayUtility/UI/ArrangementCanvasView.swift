import CoreGraphics
import SwiftUI

struct ArrangementCanvasView: View {
    let displays: [DisplayInfo]
    let onApplyOrigins: ([CGDirectDisplayID: CGPoint]) -> Void

    @State private var draftOrigins: [CGDirectDisplayID: CGPoint] = [:]
    @State private var activeDragID: CGDirectDisplayID?
    @State private var dragStartOrigin: CGPoint = .zero

    private let scale: CGFloat = 0.085

    var body: some View {
        VStack(spacing: 16) {
            if displays.count < 2 {
                ContentUnavailableView(
                    "Single Display Active",
                    systemImage: "display",
                    description: Text("Connect an external display to arrange multiple screens.")
                )
            } else {
                GeometryReader { proxy in
                    let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
                    let boundingCenter = combinedCenter

                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(.quaternary.opacity(0.3))

                        ForEach(displays) { display in
                            let origin = draftOrigins[display.id] ?? display.bounds.origin
                            let size = CGSize(
                                width: display.bounds.width * scale,
                                height: display.bounds.height * scale
                            )
                            let posX = center.x + (origin.x + display.bounds.width / 2 - boundingCenter.x) * scale
                            let posY = center.y + (origin.y + display.bounds.height / 2 - boundingCenter.y) * scale

                            displayTile(display, size: size, isDragging: activeDragID == display.id)
                                .position(x: posX, y: posY)
                                .gesture(
                                    DragGesture()
                                        .onChanged { value in
                                            if activeDragID != display.id {
                                                activeDragID = display.id
                                                dragStartOrigin = draftOrigins[display.id] ?? display.bounds.origin
                                            }
                                            let proposed = CGPoint(
                                                x: dragStartOrigin.x + value.translation.width / scale,
                                                y: dragStartOrigin.y + value.translation.height / scale
                                            )
                                            draftOrigins[display.id] = snappedOrigin(for: display, proposed: proposed)
                                        }
                                        .onEnded { _ in
                                            activeDragID = nil
                                        }
                                )
                        }
                    }
                }
                .frame(minHeight: 340)

                HStack {
                    Text("Drag any display to reposition. Edges snap automatically.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Reset") {
                        resetDraft()
                    }
                    .disabled(!hasChanges)

                    Button("Done") {
                        onApplyOrigins(draftOrigins)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!hasChanges)
                }
            }
        }
        .onAppear { resetDraft() }
        .onChange(of: displays.map(\.bounds)) { _, _ in
            resetDraft()
        }
    }

    private func displayTile(_ display: DisplayInfo, size: CGSize, isDragging: Bool) -> some View {
        let tileWidth = max(64, size.width)
        let tileHeight = max(44, size.height)

        return ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.accentColor.opacity(isDragging ? 0.55 : 0.35),
                            Color.indigo.opacity(isDragging ? 0.45 : 0.25)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            if display.isMain {
                RoundedRectangle(cornerRadius: 1)
                    .fill(.white.opacity(0.9))
                    .frame(width: tileWidth - 8, height: 4)
                    .padding(.top, 3)
            }

            VStack(spacing: 2) {
                Spacer(minLength: 0)
                Text(display.name)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                Text("\(Int(display.bounds.width))×\(Int(display.bounds.height))")
                    .font(.system(size: 9).monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .padding(6)
        }
        .frame(width: tileWidth, height: tileHeight)
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(isDragging ? Color.accentColor : Color.primary.opacity(0.35), lineWidth: isDragging ? 2.5 : 1.2)
        )
    }

    private var combinedCenter: CGPoint {
        guard !displays.isEmpty else { return .zero }
        var union = CGRect.null
        for display in displays {
            let origin = draftOrigins[display.id] ?? display.bounds.origin
            let rect = CGRect(origin: origin, size: display.bounds.size)
            union = union.union(rect)
        }
        return CGPoint(x: union.midX, y: union.midY)
    }

    private var hasChanges: Bool {
        displays.contains { display in
            guard let draft = draftOrigins[display.id] else { return false }
            return abs(draft.x - display.bounds.origin.x) > 1 || abs(draft.y - display.bounds.origin.y) > 1
        }
    }

    private func resetDraft() {
        draftOrigins = Dictionary(uniqueKeysWithValues: displays.map { ($0.id, $0.bounds.origin) })
    }

    private func snappedOrigin(for target: DisplayInfo, proposed: CGPoint) -> CGPoint {
        let threshold: CGFloat = 60
        var snapped = proposed
        let w = target.bounds.width
        let h = target.bounds.height

        for other in displays where other.id != target.id {
            let oOrigin = draftOrigins[other.id] ?? other.bounds.origin
            let oRect = CGRect(origin: oOrigin, size: other.bounds.size)

            if abs(proposed.x - oRect.maxX) < threshold { snapped.x = oRect.maxX }
            if abs((proposed.x + w) - oRect.minX) < threshold { snapped.x = oRect.minX - w }
            if abs(proposed.x - oRect.minX) < threshold { snapped.x = oRect.minX }

            if abs(proposed.y - oRect.maxY) < threshold { snapped.y = oRect.maxY }
            if abs((proposed.y + h) - oRect.minY) < threshold { snapped.y = oRect.minY - h }
            if abs(proposed.y - oRect.minY) < threshold { snapped.y = oRect.minY }
        }
        return snapped
    }
}
