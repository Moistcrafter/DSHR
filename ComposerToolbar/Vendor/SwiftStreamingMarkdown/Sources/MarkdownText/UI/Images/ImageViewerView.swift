//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import SwiftUI

extension View {
  /// Presents the built-in fullscreen image viewer for a resolved image source.
  ///
  /// The viewer is an iOS-only feature; on other platforms this is a no-op.
  @ViewBuilder
  func imageViewer(
    source: ImageData.Source?,
    alt: String,
    isPresented: Binding<Bool>,
    namespace: Namespace.ID,
    loadedData: Data?
  ) -> some View {
    #if os(iOS)
    fullScreenCover(isPresented: isPresented) {
      if #available(iOS 18, *) {
        NavigationStack {
          if let source {
            ImageViewerView(source: source, alt: alt, loadedData: loadedData) { isPresented.wrappedValue = false }
          }
        }
        .navigationTransition(.zoom(sourceID: "image", in: namespace))
      } else {
        NavigationStack {
          if let source {
            ImageViewerView(source: source, alt: alt, loadedData: loadedData) { isPresented.wrappedValue = false }
          }
        }
      }
    }
    #else
    self
    #endif
  }
}

#if os(iOS)
import QuickLook
import UIKit
import ImageIO
import UniformTypeIdentifiers
import ObjectiveC

public struct QuickLookImageView: View {
  public let image: UIImage
  public let data: Data?
  public let preparedURL: URL?
  @State private var url: URL?
  @State private var previewReady = false
  public init(image: UIImage, data: Data? = nil, preparedURL: URL? = nil) {
    self.image = image; self.data = data; self.preparedURL = preparedURL
  }

  public var body: some View {
    Group {
      if let url = preparedURL ?? url {
        ZStack {
          Preview(url: url) { previewReady = true }
          if !previewReady {
            Image(uiImage: image).resizable().scaledToFit().allowsHitTesting(false)
          }
        }
      }
      else { Image(uiImage: image).resizable().scaledToFit() }
    }
    .ignoresSafeArea()
    .task {
      guard preparedURL == nil else { return }
      let image = image
      let bytes = data
      let result = await Task.detached(priority: .userInitiated) { () -> URL? in
        guard let bytes = bytes ?? image.pngData(),
              let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              let type = CGImageSourceGetType(source),
              let ext = UTType(type as String)?.preferredFilenameExtension else { return nil }
        let candidate = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
        do { try bytes.write(to: candidate, options: .atomic); return candidate }
        catch { return nil }
      }.value
      if Task.isCancelled { if let result { try? FileManager.default.removeItem(at: result) } }
      else { url = result }
    }
    .onDisappear { if let url { try? FileManager.default.removeItem(at: url) }; url = nil }
  }

  public static func prepare(data: Data) async -> URL? {
    await Task.detached(priority: .utility) {
      guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let type = CGImageSourceGetType(source),
            let ext = UTType(type as String)?.preferredFilenameExtension else { return nil }
      let candidate = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
      do { try data.write(to: candidate, options: .atomic); return candidate }
      catch { return nil }
    }.value
  }

  private struct Preview: UIViewControllerRepresentable {
    let url: URL
    let onReady: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(url: url, onReady: onReady) }
    func makeUIViewController(context: Context) -> QLPreviewController {
      let controller = QLPreviewController()
      object_setClass(controller, Self.readyControllerClass)
      objc_setAssociatedObject(controller, &Self.coordinatorKey, context.coordinator, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
      controller.dataSource = context.coordinator
      if Self.readyControllerClass === QLPreviewController.self {
        DispatchQueue.main.async { context.coordinator.onReady() }
      }
      return controller
    }
    func updateUIViewController(_ controller: QLPreviewController, context: Context) {}
    private static var coordinatorKey: UInt8 = 0
    private static let readyControllerClass: AnyClass = {
      let superclass: AnyClass = QLPreviewController.self
      let selector = NSSelectorFromString("currentPreviewItemViewControllerIsReadyForDisplay")
      guard let inherited = class_getInstanceMethod(superclass, selector),
            let subclass = objc_allocateClassPair(superclass, "DSHReadyPreviewController", 0) else { return superclass }
      let original = method_getImplementation(inherited)
      let callback: @convention(block) (AnyObject) -> Void = { controller in
        typealias Original = @convention(c) (AnyObject, Selector) -> Void
        unsafeBitCast(original, to: Original.self)(controller, selector)
        DispatchQueue.main.async {
          (objc_getAssociatedObject(controller, &coordinatorKey) as? Coordinator)?.onReady()
        }
      }
      class_addMethod(subclass, selector, imp_implementationWithBlock(callback), method_getTypeEncoding(inherited))
      objc_registerClassPair(subclass)
      return subclass
    }()
  }
  private final class Coordinator: NSObject, QLPreviewControllerDataSource {
    let url: URL
    let onReady: () -> Void
    init(url: URL, onReady: @escaping () -> Void) { self.url = url; self.onReady = onReady }
    func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> any QLPreviewItem { url as NSURL }
  }
}

/// The built-in fullscreen image viewer presented when a user taps a rendered
/// block-level image and `ImageConfig.fullscreenViewerEnabled` is `true`.
///
/// Displays the image on a dimmed background inside a zoomable, pannable
/// `PinchZoomView`, with a close control and swipe-to-dismiss.
///
/// - Important: Image support is **experimental**. See
///   `MarkdownRenderConfig.imageConfig`.
struct ImageViewerView: View {

  let source: ImageData.Source
  let alt: String
  let loadedData: Data?
  let onDismiss: () -> Void
  @Environment(\.markdownController) private var controller
  @State private var image: UIImage?
  @State private var failed = false

  var body: some View {
    ZStack {
      Color.black
        .ignoresSafeArea()

      if let image {
        QuickLookImageView(image: image, data: loadedData)
          .accessibilityLabel(alt.isEmpty ? Text(String.imageLabel) : Text(alt))
      } else if failed {
        BlockImageFailureView()
      } else {
        ProgressView().tint(.white)
      }

    }
    .toolbar {
      ToolbarItem(placement: .topBarLeading) {
        Button(action: onDismiss) { Image(systemName: "xmark") }
          .accessibilityLabel(Text(String.imageViewerCloseLabel))
      }
    }
    .toolbarBackground(.hidden, for: .navigationBar)
    .preferredColorScheme(.dark)
    .task {
      switch source {
      case .remote(let url):
        if let loadedData { image = UIImage(data: loadedData) }
        else if let (data, _) = try? await URLSession.shared.data(from: url) { image = UIImage(data: data) }
      case .assetCatalog(let name): image = UIImage(named: name)
      case .bundledResource(let fileName, let ext):
        image = await fileName.bundledResourceImage(withExtension: ext, controller: controller)
      }
      failed = image == nil
    }
  }
}

#endif
