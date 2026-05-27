# cropXport

A lightweight macOS tool to quickly crop, resize, and export images.

## 🚀 Why cropXport?
Preparing images for the web (like banners or WordPress catalogs) shouldn't require opening heavy graphic editors that consume memory and time. **cropXport** is designed as a fast, native, and frictionless utility, built exclusively for macOS workflows. 

Load your image, crop with precision, adjust the size, and export your optimized file. Done in seconds.

## ✨ Features
* **Native & Ultra-lightweight:** Built with SwiftUI and AppKit. Opens instantly, without long loading times.
* **Pixel-Perfect Cropping:** Integrated Photoshop-style rulers that adjust to zoom, 1px outlined borders for absolute precision, and no misleading minimum size limits.
* **Smart Resizing:** Automatically maintain the aspect ratio when scaling.
* **Optimized Export:** Support for JPG, PNG, and **WEBP** (the latter using the pre-bundled official `cwebp` engine).
* **Real-time Size Estimation:** See exactly how much your image will weigh before exporting.
* **Private & Secure:** All processing is 100% local. No cloud uploads, ensuring total privacy of your files.

## 🛠 Installation & Build

Since `cropXport` is written in pure Swift without heavy third-party dependencies, you don't need complex package managers.

### Prerequisites
You only need Apple's **Command Line Tools** installed on your Mac. If you don't have them, open a terminal and run:
```bash
xcode-select --install
```

### Build Steps
1. Clone this repository to your local machine:
```bash
git clone https://github.com/YOUR_USERNAME/cropXport.git
cd cropXport
```

2. Run the build script. This will compile the Swift files, bundle the resources (like the `cwebp` binary and the app icon), and generate your `.app` executable:
```bash
chmod +x build.sh
./build.sh
```

3. Move the newly generated application to your Applications (or Desktop) folder:
```bash
mv cropXport.app /Applications/
```

## 💻 Usage
1. **Import:** Drag and drop your image (or click) onto the cropXport interface to load it.
2. **Crop Mode:** Enable the crop mode in the right panel. Adjust the selection area using the handles. You can *pan* (drag) and *zoom* into the image with your trackpad for granular control.
3. **Resize:** Specify the output pixel width and height in the "Resize" section. 
4. **Optimize & Export:** Select your preferred format and adjust the quality slider while watching the weight estimation update. Finally, click "Export Image".

## 📦 Technologies & Components
* **SwiftUI & AppKit:** For a modern, fluid, and native interface.
* **CoreImage & ImageIO:** Apple's high-performance graphic pipeline for manipulating pixels.
* **cwebp (Google):** Bundled CLI binary to ensure flawless WebP compression without relying on the host OS native support.

## 🔒 Privacy & Data Handling
The project was structured with privacy in mind. All exports or conversions requiring intermediate files are strictly housed in the system's protected temporary directory, utilizing cryptographic identifiers (UUIDs). All temporary information is purged from memory and storage as soon as the task finishes. The application **does not** make any external internet connections.

---
*Made for Mac.*
