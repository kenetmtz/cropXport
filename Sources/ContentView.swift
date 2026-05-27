import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var imageURL: URL?
    @State private var image: NSImage?
    @State private var originalSize: NSSize = .zero
    @State private var originalFileSize: Int64 = 0
    @State private var estimatedFileSize: Int = 0
    
    @State private var targetWidth: String = ""
    @State private var targetHeight: String = ""
    @State private var keepAspectRatio: Bool = true
    @State private var format: String = "WEBP"
    @State private var quality: Double = 80.0
    
    @State private var isProcessing: Bool = false
    @State private var statusMessage: String = ""
    
    // Crop & Zoom State
    @State private var isCropMode: Bool = false
    @State private var showRulers: Bool = true
    @State private var zoomScale: CGFloat = 1.0
    @State private var lastZoomScale: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero
    @State private var lastPanOffset: CGSize = .zero
    @State private var cropRectView: CGRect = .zero
    @State private var actualCropRect: CGRect? = nil
    @State private var renderSize: CGSize = .zero
    
    let formats = ["JPG", "PNG", "WEBP"]
    
    var currentAspectRatio: CGFloat {
        let crop = isCropMode ? calculateActualCropRect() : actualCropRect
        if let c = crop, c.width > 0, c.height > 0 {
            return c.width / c.height
        }
        return originalSize.width > 0 ? originalSize.width / originalSize.height : 1.0
    }
    
    var body: some View {
        HStack(spacing: 0) {
            // Left Side - Image Drop/Preview Zone
            VStack {
                if let img = image {
                    VStack(spacing: 0) {
                        if showRulers {
                            HStack(spacing: 0) {
                                Color(NSColor.controlBackgroundColor)
                                    .frame(width: 20, height: 20)
                                    .overlay(
                                        Rectangle().stroke(Color.gray.opacity(0.3), lineWidth: 1)
                                    )
                                RulerView(axis: .horizontal, renderSize: renderSize, originalSize: originalSize, zoomScale: zoomScale, panOffset: panOffset)
                                    .frame(height: 20)
                            }
                        }
                        
                        HStack(spacing: 0) {
                            if showRulers {
                                RulerView(axis: .vertical, renderSize: renderSize, originalSize: originalSize, zoomScale: zoomScale, panOffset: panOffset)
                                    .frame(width: 20)
                            }
                            
                            GeometryReader { geo in
                                let imageAspect = originalSize.width / originalSize.height
                                let geoAspect = geo.size.width / geo.size.height
                                
                                let renderWidth = imageAspect > geoAspect ? geo.size.width : geo.size.height * imageAspect
                                let renderHeight = imageAspect > geoAspect ? geo.size.width / imageAspect : geo.size.height
                                let newRenderSize = CGSize(width: renderWidth, height: renderHeight)
                                
                                ZStack {
                                    Image(nsImage: img)
                                        .resizable()
                                        .frame(width: renderWidth, height: renderHeight)
                                    
                                    if isCropMode {
                                        CropOverlay(cropRect: $cropRectView, viewSize: newRenderSize)
                                            .onAppear {
                                                if cropRectView == .zero {
                                                    cropRectView = CGRect(x: renderWidth * 0.1, y: renderHeight * 0.1, width: renderWidth * 0.8, height: renderHeight * 0.8)
                                                }
                                            }
                                    }
                                }
                                .frame(width: renderWidth, height: renderHeight)
                                .scaleEffect(zoomScale)
                                .offset(panOffset)
                                .position(x: geo.size.width / 2, y: geo.size.height / 2)
                                .gesture(
                                    SimultaneousGesture(
                                        MagnificationGesture()
                                            .onChanged { val in zoomScale = max(1.0, lastZoomScale * val) }
                                            .onEnded { _ in lastZoomScale = zoomScale },
                                        DragGesture()
                                            .onChanged { val in 
                                                panOffset = CGSize(width: lastPanOffset.width + val.translation.width, height: lastPanOffset.height + val.translation.height)
                                            }
                                            .onEnded { _ in lastPanOffset = panOffset }
                                    )
                                )
                                .onAppear { self.renderSize = newRenderSize }
                                .onChange(of: newRenderSize) { _, sz in self.renderSize = sz }
                            }
                            .clipped() // Ensure scaled image doesn't bleed out of GeometryReader
                        }
                    }
                    .background(Color.black.opacity(0.1))
                    .cornerRadius(12)
                    .padding()
                    
                    HStack {
                        Text("Original: \(Int(originalSize.width)) x \(Int(originalSize.height)) (\(formatBytes(originalFileSize)))")
                        Spacer()
                        if isCropMode {
                            let rect = calculateActualCropRect()
                            Text("Crop: \(Int(rect.width)) x \(Int(rect.height))")
                                .foregroundColor(.accentColor)
                                .bold()
                        }
                    }
                    .foregroundColor(.secondary)
                    .padding(.horizontal)
                    .padding(.bottom)
                } else {
                    VStack(spacing: 20) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 80))
                            .foregroundColor(.accentColor)
                        Text("Drag & Drop Image Here")
                            .font(.title2).bold()
                        Text("or click anywhere to select a file")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(NSColor.controlBackgroundColor))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(NSColor.windowBackgroundColor))
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                providers.first?.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { (item, error) in
                    if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                        loadImage(url: url)
                    }
                }
                return true
            }
            .onTapGesture {
                if image == nil { selectImage() }
            }
            
            Divider()
            
            // Right Side - Sidebar Controls
            VStack(alignment: .leading, spacing: 20) {
                Text("Optimization")
                    .font(.title3).bold()
                
                Group {
                    Toggle("Crop Mode", isOn: $isCropMode)
                        .onChange(of: isCropMode) { _, val in
                            if val {
                                zoomScale = 1.0
                                lastZoomScale = 1.0
                                panOffset = .zero
                                lastPanOffset = .zero
                                let crop = calculateActualCropRect()
                                self.targetWidth = "\(Int(crop.width))"
                                self.targetHeight = "\(Int(crop.height))"
                            } else {
                                actualCropRect = calculateActualCropRect()
                                updateEstimatedSize()
                            }
                        }
                    if isCropMode {
                        Text("Drag corners to crop. Zoom/Pan to adjust.").font(.caption).foregroundColor(.secondary)
                    }
                    Toggle("Show Rulers", isOn: $showRulers)
                }
                
                Divider()
                
                Group {
                    Text("Resize").font(.subheadline).bold()
                    HStack {
                        VStack(alignment: .leading) {
                            Text("Width").font(.caption)
                            TextField("", text: Binding(
                                get: { self.targetWidth },
                                set: { val in
                                    self.targetWidth = val
                                    if keepAspectRatio, let w = Double(val) {
                                        self.targetHeight = "\(Int(w / currentAspectRatio))"
                                    }
                                    debounceEstimate()
                                }
                            ))
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                        }
                        VStack(alignment: .leading) {
                            Text("Height").font(.caption)
                            TextField("", text: Binding(
                                get: { self.targetHeight },
                                set: { val in
                                    self.targetHeight = val
                                    if keepAspectRatio, let h = Double(val) {
                                        self.targetWidth = "\(Int(h * currentAspectRatio))"
                                    }
                                    debounceEstimate()
                                }
                            ))
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                        }
                    }
                    Toggle("Keep Aspect Ratio", isOn: $keepAspectRatio)
                        .font(.caption)
                }
                
                Divider()
                
                Group {
                    Text("Export Format").font(.subheadline).bold()
                    Picker("", selection: $format) {
                        ForEach(formats, id: \.self) {
                            Text($0)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .onChange(of: format) { _, _ in debounceEstimate() }
                }
                
                Divider()
                
                Group {
                    HStack {
                        Text("Quality").font(.subheadline).bold()
                        Spacer()
                        Text("\(Int(quality))%")
                    }
                    Slider(value: $quality, in: 1...100, step: 1)
                        .onChange(of: quality) { _, _ in debounceEstimate() }
                }
                
                Spacer()
                
                VStack(alignment: .leading) {
                    Text("Estimated Size:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(estimatedFileSize > 0 ? formatBytes(Int64(estimatedFileSize)) : "Calculating...")
                        .font(.title3).bold()
                        .foregroundColor(.accentColor)
                }
                .padding(.vertical, 8)
                
                if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .font(.callout)
                        .foregroundColor(statusMessage.contains("Success") ? .green : .red)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .background(statusMessage.contains("Success") ? Color.green.opacity(0.1) : Color.red.opacity(0.1))
                        .cornerRadius(8)
                }
                
                Button(action: exportImage) {
                    Text(isProcessing ? "Processing..." : "Export Image")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(8)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(imageURL == nil || isProcessing)
            }
            .padding(20)
            .frame(width: 320)
            .background(Color(NSColor.controlBackgroundColor))
        }
        .frame(minWidth: 850, minHeight: 650)
        .onChange(of: cropRectView) { _, _ in
            if isCropMode {
                let crop = calculateActualCropRect()
                self.targetWidth = "\(Int(crop.width))"
                self.targetHeight = "\(Int(crop.height))"
                debounceEstimate()
            }
        }
    }
    
    func selectImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            loadImage(url: url)
        }
    }
    
    func loadImage(url: URL) {
        if let attr = try? FileManager.default.attributesOfItem(atPath: url.path),
           let size = attr[.size] as? NSNumber {
            originalFileSize = size.int64Value
        }
        
        if let nsImage = NSImage(contentsOf: url) {
            var pixelSize = nsImage.size
            if let tiff = nsImage.tiffRepresentation, let bmp = NSBitmapImageRep(data: tiff) {
                pixelSize = NSSize(width: CGFloat(bmp.pixelsWide), height: CGFloat(bmp.pixelsHigh))
            }
            
            DispatchQueue.main.async {
                self.imageURL = url
                self.image = nsImage
                self.originalSize = pixelSize // use pixel size for math
                self.targetWidth = "\(Int(pixelSize.width))"
                self.targetHeight = "\(Int(pixelSize.height))"
                self.statusMessage = ""
                self.isCropMode = false
                self.actualCropRect = nil
                self.cropRectView = .zero
                self.zoomScale = 1.0
                self.lastZoomScale = 1.0
                self.panOffset = .zero
                self.lastPanOffset = .zero
                self.updateEstimatedSize()
            }
        }
    }
    
    func calculateActualCropRect() -> CGRect {
        guard renderSize.width > 0, renderSize.height > 0, originalSize.width > 0, originalSize.height > 0 else { return .zero }
        
        let scaleX = originalSize.width / renderSize.width
        let scaleY = originalSize.height / renderSize.height
        
        let imageX = cropRectView.minX * scaleX
        let imageY = cropRectView.minY * scaleY
        let imageW = cropRectView.width * scaleX
        let imageH = cropRectView.height * scaleY
        
        return CGRect(
            x: max(0, imageX),
            y: max(0, imageY),
            width: min(originalSize.width - max(0, imageX), imageW),
            height: min(originalSize.height - max(0, imageY), imageH)
        )
    }
    
    @State private var estimationTask: DispatchWorkItem?
    
    func debounceEstimate() {
        estimationTask?.cancel()
        let task = DispatchWorkItem {
            self.updateEstimatedSize()
        }
        estimationTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: task)
    }
    
    func updateEstimatedSize() {
        guard let url = imageURL else { return }
        let w = Int(targetWidth)
        let h = Int(targetHeight)
        let fmt = self.format
        let q = self.quality
        let crop = isCropMode ? calculateActualCropRect() : actualCropRect
        
        DispatchQueue.global(qos: .background).async {
            let size = ImageProcessor.estimateFileSize(imageURL: url, format: fmt, quality: q, width: w, height: h, cropRect: crop)
            DispatchQueue.main.async {
                self.estimatedFileSize = size
            }
        }
    }
    
    func exportImage() {
        guard let url = imageURL else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = []
        let newName = url.deletingPathExtension().lastPathComponent + "_optimized." + format.lowercased()
        panel.nameFieldStringValue = newName
        
        if panel.runModal() == .OK, let saveURL = panel.url {
            isProcessing = true
            statusMessage = "Processing..."
            
            let w = Int(targetWidth)
            let h = Int(targetHeight)
            let crop = isCropMode ? calculateActualCropRect() : actualCropRect
            
            DispatchQueue.global(qos: .userInitiated).async {
                let success = ImageProcessor.processAndExport(
                    imageURL: url,
                    destURL: saveURL,
                    format: self.format,
                    quality: self.quality,
                    width: w,
                    height: h,
                    cropRect: crop
                )
                DispatchQueue.main.async {
                    self.isProcessing = false
                    self.statusMessage = success ? "Success! Saved as \(format)." : "Failed to process image."
                }
            }
        }
    }
    
    func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

struct RulerView: View {
    enum Axis { case horizontal, vertical }
    var axis: Axis
    var renderSize: CGSize
    var originalSize: NSSize
    var zoomScale: CGFloat
    var panOffset: CGSize
    
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(NSColor.controlBackgroundColor)))
            
            var borderPath = Path()
            if axis == .horizontal {
                borderPath.move(to: CGPoint(x: 0, y: size.height))
                borderPath.addLine(to: CGPoint(x: size.width, y: size.height))
            } else {
                borderPath.move(to: CGPoint(x: size.width, y: 0))
                borderPath.addLine(to: CGPoint(x: size.width, y: size.height))
            }
            context.stroke(borderPath, with: .color(Color.gray.opacity(0.5)), lineWidth: 1)
            
            guard renderSize.width > 0, renderSize.height > 0 else { return }
            
            let pointsPerPixel: CGFloat
            let imageEdgeCoord: CGFloat
            let maxCoord: CGFloat
            
            if axis == .horizontal {
                pointsPerPixel = (renderSize.width / originalSize.width) * zoomScale
                imageEdgeCoord = size.width / 2 + panOffset.width - (renderSize.width * zoomScale) / 2
                maxCoord = size.width
            } else {
                pointsPerPixel = (renderSize.height / originalSize.height) * zoomScale
                imageEdgeCoord = size.height / 2 + panOffset.height - (renderSize.height * zoomScale) / 2
                maxCoord = size.height
            }
            
            let targetPixelStep = 80.0 / Double(pointsPerPixel)
            let step = niceStep(for: targetPixelStep)
            
            let minP = Double((0 - imageEdgeCoord) / pointsPerPixel)
            let maxP = Double((maxCoord - imageEdgeCoord) / pointsPerPixel)
            
            let startP = ceil(minP / step) * step
            
            var p = startP
            while p <= maxP {
                let coord = CGFloat(p) * pointsPerPixel + imageEdgeCoord
                
                var tickPath = Path()
                if axis == .horizontal {
                    tickPath.move(to: CGPoint(x: coord, y: size.height - 8))
                    tickPath.addLine(to: CGPoint(x: coord, y: size.height))
                    
                    let text = Text("\(Int(p))").font(.system(size: 9)).foregroundColor(.primary)
                    context.draw(text, at: CGPoint(x: coord + 3, y: size.height / 2), anchor: .leading)
                } else {
                    tickPath.move(to: CGPoint(x: size.width - 8, y: coord))
                    tickPath.addLine(to: CGPoint(x: size.width, y: coord))
                    
                    context.drawLayer { ctx in
                        let text = Text("\(Int(p))").font(.system(size: 9)).foregroundColor(.primary)
                        ctx.translateBy(x: size.width / 2, y: coord - 3)
                        ctx.rotate(by: .degrees(-90))
                        ctx.draw(text, at: .zero, anchor: .leading)
                    }
                }
                context.stroke(tickPath, with: .color(.primary), lineWidth: 1)
                
                let minorStep = step / 10
                for i in 1..<10 {
                    let minorP = p + minorStep * Double(i)
                    if minorP > maxP { break }
                    let minorCoord = CGFloat(minorP) * pointsPerPixel + imageEdgeCoord
                    var minorPath = Path()
                    let tickLen: CGFloat = (i == 5) ? 5 : 3
                    if axis == .horizontal {
                        minorPath.move(to: CGPoint(x: minorCoord, y: size.height - tickLen))
                        minorPath.addLine(to: CGPoint(x: minorCoord, y: size.height))
                    } else {
                        minorPath.move(to: CGPoint(x: size.width - tickLen, y: minorCoord))
                        minorPath.addLine(to: CGPoint(x: size.width, y: minorCoord))
                    }
                    context.stroke(minorPath, with: .color(.secondary), lineWidth: 0.5)
                }
                p += step
            }
        }
    }
    
    func niceStep(for target: Double) -> Double {
        if target <= 0 || target.isNaN || target.isInfinite { return 100 }
        let power = floor(log10(target))
        let fraction = target / pow(10, power)
        let niceFraction: Double
        if fraction <= 1.5 { niceFraction = 1.0 }
        else if fraction <= 3 { niceFraction = 2.0 }
        else if fraction <= 7 { niceFraction = 5.0 }
        else { niceFraction = 10.0 }
        return niceFraction * pow(10, power)
    }
}

struct CropOverlay: View {
    @Binding var cropRect: CGRect
    var viewSize: CGSize
    let handleSize: CGFloat = 20
    
    var body: some View {
        ZStack {
            Path { path in
                path.addRect(CGRect(origin: .zero, size: viewSize))
                path.addRect(cropRect)
            }
            .fill(Color.black.opacity(0.6), style: FillStyle(eoFill: true))
            
            Rectangle()
                .stroke(Color.white, style: StrokeStyle(lineWidth: 1, dash: [4]))
                .frame(width: cropRect.width, height: cropRect.height)
                .position(x: cropRect.midX, y: cropRect.midY)
            
            // Top Left Handle
            HandleView()
                .position(x: cropRect.minX, y: cropRect.minY)
                .gesture(DragGesture().onChanged { val in
                    let newX = max(0, min(val.location.x, cropRect.maxX - 5))
                    let newY = max(0, min(val.location.y, cropRect.maxY - 5))
                    cropRect = CGRect(x: newX, y: newY, width: cropRect.maxX - newX, height: cropRect.maxY - newY)
                })
            
            // Bottom Right Handle
            HandleView()
                .position(x: cropRect.maxX, y: cropRect.maxY)
                .gesture(DragGesture().onChanged { val in
                    let newX = min(viewSize.width, max(val.location.x, cropRect.minX + 5))
                    let newY = min(viewSize.height, max(val.location.y, cropRect.minY + 5))
                    cropRect = CGRect(x: cropRect.minX, y: cropRect.minY, width: newX - cropRect.minX, height: newY - cropRect.minY)
                })
        }
    }
}

struct HandleView: View {
    var body: some View {
        Circle()
            .fill(Color.accentColor)
            .frame(width: 20, height: 20)
            .overlay(Circle().stroke(Color.white, lineWidth: 2))
            .shadow(radius: 2)
    }
}
