import SwiftUI

struct ManualCropView: View {
    let image: CGImage
    let confirm: (CGImage) -> Void
    @State private var start = CGPoint(x: 0.2, y: 0.5)
    @State private var end = CGPoint(x: 0.8, y: 0.8)

    var body: some View {
        Text("Drag the two corners to crop.").font(.subheadline)
        Image(decorative: image, scale: 1)
            .resizable().scaledToFit()
            .overlay {
                GeometryReader { proxy in
                    let size = proxy.size
                    let selection = rect(in: size)
                    ZStack(alignment: .topLeading) {
                        Path { path in
                            path.addRect(CGRect(origin: .zero, size: size))
                            path.addRect(selection)
                        }.fill(.black.opacity(0.55), style: FillStyle(eoFill: true))
                        Rectangle().stroke(.white, lineWidth: 2)
                            .frame(width: selection.width, height: selection.height)
                            .offset(x: selection.minX, y: selection.minY)
                        handle(start, in: size, first: true)
                        handle(end, in: size, first: false)
                    }.coordinateSpace(name: "crop")
                }
            }
            .padding(12)
        Button("Save Crop to Photos") {
            if let result = image.cropping(to: rect(in: CGSize(width: image.width, height: image.height)).integral) {
                confirm(result)
            }
        }.buttonStyle(.borderedProminent).tint(.pink)
    }

    private func rect(in size: CGSize) -> CGRect {
        CGRect(x: start.x * size.width, y: start.y * size.height,
               width: (end.x - start.x) * size.width, height: (end.y - start.y) * size.height)
    }

    private func handle(_ point: CGPoint, in size: CGSize, first: Bool) -> some View {
        Circle().fill(.pink).stroke(.white, lineWidth: 2)
            .frame(width: 20, height: 20).frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("crop")).onChanged { value in
                let x = value.location.x / size.width
                let y = value.location.y / size.height
                if first {
                    start = CGPoint(x: max(0, min(x, end.x - 0.05)), y: max(0, min(y, end.y - 0.05)))
                } else {
                    end = CGPoint(x: min(1, max(x, start.x + 0.05)), y: min(1, max(y, start.y + 0.05)))
                }
            })
            .position(x: point.x * size.width, y: point.y * size.height)
    }
}
