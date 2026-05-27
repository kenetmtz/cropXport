import Cocoa
import CoreImage
import UniformTypeIdentifiers

class ImageProcessor {
    static func process(imageURL: URL, format: String, quality: Double, width: Int?, height: Int?, cropRect: CGRect?) -> Data? {
        guard let nsImage = NSImage(contentsOf: imageURL) else { return nil }
        
        // Force the image into a pixel-perfect, orientation-baked CGImage
        guard let tiffData = nsImage.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let cgImage = bitmap.cgImage else { return nil }
              
        var finalCGImage = cgImage
        
        // 1. Crop (Top-Left Origin, Pixel Coordinates)
        if let crop = cropRect, crop.width > 0, crop.height > 0 {
            if let croppedCG = cgImage.cropping(to: crop) {
                finalCGImage = croppedCG
            }
        }
        
        // 2. Resize
        if let w = width, let h = height, w > 0, h > 0 {
            if finalCGImage.width != w || finalCGImage.height != h {
                if let resizedCG = resizeCGImage(image: finalCGImage, w: w, h: h) {
                    finalCGImage = resizedCG
                }
            }
        }
        
        // 3. Export
        let finalBitmap = NSBitmapImageRep(cgImage: finalCGImage)
        var data: Data?
        let properties: [NSBitmapImageRep.PropertyKey: Any] = [.compressionFactor: quality / 100.0]
        
        if format == "JPG" {
            data = finalBitmap.representation(using: .jpeg, properties: properties)
        } else if format == "PNG" {
            data = finalBitmap.representation(using: .png, properties: [:])
        } else if format == "WEBP" {
            // Use bundled cwebp binary since CGImageDestination doesn't support WebP
            data = encodeWebP(cgImage: finalCGImage, quality: quality)
        }
        return data
    }

    static func processAndExport(imageURL: URL, destURL: URL, format: String, quality: Double, width: Int?, height: Int?, cropRect: CGRect?) -> Bool {
        if let data = process(imageURL: imageURL, format: format, quality: quality, width: width, height: height, cropRect: cropRect) {
            do {
                try data.write(to: destURL)
                return true
            } catch {
                print("Error saving: \(error)")
            }
        }
        return false
    }
    
    static func estimateFileSize(imageURL: URL, format: String, quality: Double, width: Int?, height: Int?, cropRect: CGRect?) -> Int {
        if let data = process(imageURL: imageURL, format: format, quality: quality, width: width, height: height, cropRect: cropRect) {
            return data.count
        }
        return 0
    }
    
    static func resizeCGImage(image: CGImage, w: Int, h: Int) -> CGImage? {
        let colorSpace = image.colorSpace ?? CGColorSpaceCreateDeviceRGB()
        // Handle alpha info correctly for resizing context
        var bitmapInfo = image.bitmapInfo.rawValue
        let alphaInfo = image.alphaInfo
        
        // CGContext requires specific alpha info. If the image doesn't match a supported format, force it to premultiplied first.
        if alphaInfo == .none || alphaInfo == .alphaOnly {
            bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        }
        
        guard let context = CGContext(data: nil,
                                      width: w,
                                      height: h,
                                      bitsPerComponent: 8,
                                      bytesPerRow: 0,
                                      space: colorSpace,
                                      bitmapInfo: bitmapInfo) else {
            // Fallback context creation if the original bitmapInfo was incompatible
            guard let fallbackContext = CGContext(data: nil,
                                                  width: w,
                                                  height: h,
                                                  bitsPerComponent: 8,
                                                  bytesPerRow: 0,
                                                  space: colorSpace,
                                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                return nil
            }
            fallbackContext.interpolationQuality = .high
            fallbackContext.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return fallbackContext.makeImage()
        }
        
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return context.makeImage()
    }
    
    static func encodeWebP(cgImage: CGImage, quality: Double) -> Data? {
        let tempDir = FileManager.default.temporaryDirectory
        let pngPath = tempDir.appendingPathComponent(UUID().uuidString + ".png")
        let webpPath = tempDir.appendingPathComponent(UUID().uuidString + ".webp")
        
        // Write PNG temp file
        let bitmap = NSBitmapImageRep(cgImage: cgImage)
        guard let pngData = bitmap.representation(using: .png, properties: [:]) else { return nil }
        do {
            try pngData.write(to: pngPath)
        } catch {
            print("Error writing temp PNG: \(error)")
            return nil
        }
        
        // Find cwebp binary in app bundle
        let cwebpPath: String
        if let bundlePath = Bundle.main.path(forResource: "cwebp", ofType: nil) {
            cwebpPath = bundlePath
        } else {
            // Fallback: look next to the executable
            let execURL = URL(fileURLWithPath: CommandLine.arguments[0])
            let siblingPath = execURL.deletingLastPathComponent().appendingPathComponent("cwebp").path
            if FileManager.default.fileExists(atPath: siblingPath) {
                cwebpPath = siblingPath
            } else {
                print("cwebp not found in bundle")
                // Clean up
                try? FileManager.default.removeItem(at: pngPath)
                return nil
            }
        }
        
        // Run cwebp
        let process = Process()
        process.executableURL = URL(fileURLWithPath: cwebpPath)
        process.arguments = ["-q", "\(Int(quality))", pngPath.path, "-o", webpPath.path]
        
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            print("Error running cwebp: \(error)")
            try? FileManager.default.removeItem(at: pngPath)
            return nil
        }
        
        // Read result
        var result: Data? = nil
        if process.terminationStatus == 0 {
            result = try? Data(contentsOf: webpPath)
        } else {
            print("cwebp failed with status \(process.terminationStatus)")
        }
        
        // Clean up temp files
        try? FileManager.default.removeItem(at: pngPath)
        try? FileManager.default.removeItem(at: webpPath)
        
        return result
    }
}
