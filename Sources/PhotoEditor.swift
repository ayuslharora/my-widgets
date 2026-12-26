import SwiftUI

struct Picked: Identifiable { let photo: Photo, image: CGImage, crops: [String: Crop]; var id: String { photo.id } }

/// The photo in the widget's own shape. Drag to move it, pinch or use the slider to zoom.
struct PhotoEditor: View {
    let image: CGImage
    @State var crops: [String: Crop]
    let done: ([String: Crop]?) -> Void
    @State private var shape = PhotoShape.wide
    @State private var start: Crop?
    private var crop: Crop { crops[shape.rawValue] ?? Crop() }
    private var size: CGSize { CGSize(width: image.width, height: image.height) }
    private func set(_ c: Crop) {
        var c = c; c.zoom = min(max(c.zoom, 1), 5)
        // Keep the middle inside the photo, so dragging back from an edge responds at once.
        let r = c.rect(size, shape.ratio); c.x = r.midX / size.width; c.y = r.midY / size.height
        crops[shape.rawValue] = c
    }
    var body: some View {
        let box = shape == .wide ? CGSize(width: 400, height: 400 / shape.ratio) : CGSize(width: 260, height: 260)
        let r = crop.rect(size, shape.ratio), scale = box.width / r.width
        VStack(spacing: 16) {
            Picker("Widget shape", selection: $shape) { Text("Wide").tag(PhotoShape.wide); Text("Square").tag(PhotoShape.square) }.pickerStyle(.segmented).labelsHidden().frame(width: 200)
            Color.clear.frame(width: box.width, height: box.height)
                .overlay(alignment: .topLeading) {
                    Image(decorative: image, scale: 1).resizable().interpolation(.high).frame(width: size.width * scale, height: size.height * scale).offset(x: -r.minX * scale, y: -r.minY * scale)
                }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 1).onChanged { g in
                    let s = start ?? crop; start = s
                    set(Crop(x: s.x - g.translation.width / scale / size.width, y: s.y - g.translation.height / scale / size.height, zoom: s.zoom))
                }.onEnded { _ in start = nil })
                .simultaneousGesture(MagnifyGesture().onChanged { g in
                    let s = start ?? crop; start = s
                    set(Crop(x: s.x, y: s.y, zoom: s.zoom * g.magnification))
                }.onEnded { _ in start = nil })
                .accessibilityLabel("Photo, drag to move").frame(height: 260)
            HStack {
                Image(systemName: "minus.magnifyingglass")
                Slider(value: Binding { crop.zoom } set: { set(Crop(x: crop.x, y: crop.y, zoom: $0)) }, in: 1...5) { Text("Zoom") }.labelsHidden()
                Image(systemName: "plus.magnifyingglass")
            }.frame(width: 300)
            Text(shape == .wide ? "Drag the photo to move it. This is for the medium widget." : "Drag the photo to move it. This is for the small and large widgets.").font(.callout).foregroundStyle(.secondary)
            HStack { Button("Cancel") { done(nil) }.keyboardShortcut(.cancelAction); Spacer(); Button("Save") { done(crops) }.keyboardShortcut(.defaultAction) }
        }.padding(20).frame(width: 440)
    }
}
