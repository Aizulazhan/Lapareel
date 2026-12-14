import Flutter
import UIKit
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private var downloadChannel: FlutterMethodChannel?
  private var downloadResult: FlutterResult?
  private var downloadFile: URL?

  private func finishDownload(_ value: Any?) {
    if let file = downloadFile { try? FileManager.default.removeItem(at: file) }
    downloadFile = nil
    let result = downloadResult
    downloadResult = nil
    result?(value)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finishDownload(nil)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    finishDownload("Video downloaded.")
  }
  private var editorChannel: FlutterMethodChannel?
  override func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LapareelVideoEditor") else { return }
    let downloader = FlutterMethodChannel(name: "lapareel/video_download", binaryMessenger: registrar.messenger())
    downloadChannel = downloader
    downloader.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      guard call.method == "download" else { result(FlutterMethodNotImplemented); return }
      guard self.downloadResult == nil else { result(FlutterError(code: "busy", message: "A download is in progress", details: nil)); return }
      guard let args = call.arguments as? [String: Any], let raw = args["url"] as? String,
            let url = URL(string: raw), ["https", "http"].contains(url.scheme ?? "") else {
        result(FlutterError(code: "input", message: "Invalid video URL", details: nil)); return
      }
      self.downloadResult = result
      URLSession.shared.downloadTask(with: url) { location, response, error in
        do {
          guard error == nil, let location = location, let response = response as? HTTPURLResponse,
                (200...299).contains(response.statusCode) else { throw error ?? NSError(domain: "download", code: 1) }
          let ext = url.pathExtension.lowercased() == "mov" ? "mov" : "mp4"
          let file = FileManager.default.temporaryDirectory.appendingPathComponent("lapareel_\(UUID().uuidString).\(ext)")
          try FileManager.default.moveItem(at: location, to: file)
          DispatchQueue.main.async {
            self.downloadFile = file
            let activeWindow = UIApplication.shared.connectedScenes
              .compactMap { $0 as? UIWindowScene }
              .flatMap { $0.windows }
              .first { $0.isKeyWindow }
            guard var presenter = activeWindow?.rootViewController ?? self.window?.rootViewController else {
              self.finishDownload(FlutterError(code: "download", message: "Could not open file picker", details: nil)); return
            }
            while let presented = presenter.presentedViewController { presenter = presented }
            let picker = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
            picker.delegate = self
            presenter.present(picker, animated: true)
          }
        } catch {
          DispatchQueue.main.async { self.finishDownload(FlutterError(code: "download", message: error.localizedDescription, details: nil)) }
        }
      }.resume()
    }
    let channel = FlutterMethodChannel(name: "lapareel/video_editor", binaryMessenger: registrar.messenger())
    editorChannel = channel
    channel.setMethodCallHandler { call, result in
      guard let args = call.arguments as? [String: Any], let path = args["path"] as? String else {
        result(FlutterError(code: "input", message: "Missing video", details: nil)); return
      }
      let asset = AVURLAsset(url: URL(fileURLWithPath: path))
      if call.method == "frame" {
        DispatchQueue.global(qos: .userInitiated).async {
          do {
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 720, height: 1280)
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = .zero
            let time = CMTime(value: (args["timeMs"] as? NSNumber)?.int64Value ?? 0, timescale: 1000)
            let image = try generator.copyCGImage(at: time, actualTime: nil)
            guard let data = UIImage(cgImage: image).jpegData(compressionQuality: 0.85) else { throw NSError(domain: "frame", code: 1) }
            DispatchQueue.main.async { result(FlutterStandardTypedData(bytes: data)) }
          } catch { DispatchQueue.main.async { result(FlutterError(code: "frame", message: error.localizedDescription, details: nil)) } }
        }
      } else if call.method == "export" {
        guard let start = args["startMs"] as? NSNumber, let end = args["endMs"] as? NSNumber,
              let volume = args["volume"] as? NSNumber, end.int64Value > start.int64Value,
              let exporter = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
          result(FlutterError(code: "export", message: "Invalid video edits", details: nil)); return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("edited_\(UUID().uuidString).mp4")
        exporter.outputURL = url
        exporter.outputFileType = .mp4
        exporter.shouldOptimizeForNetworkUse = true
        exporter.timeRange = CMTimeRange(start: CMTime(value: start.int64Value, timescale: 1000), duration: CMTime(value: end.int64Value - start.int64Value, timescale: 1000))
        let mix = AVMutableAudioMix()
        mix.inputParameters = asset.tracks(withMediaType: .audio).map { track in
          let input = AVMutableAudioMixInputParameters(track: track)
          input.setVolume(volume.floatValue, at: .zero)
          return input
        }
        exporter.audioMix = mix
        exporter.exportAsynchronously {
          DispatchQueue.main.async {
            if exporter.status == .completed { result(url.path) }
            else {
              try? FileManager.default.removeItem(at: url)
              result(FlutterError(code: "export", message: exporter.error?.localizedDescription ?? "Video export failed", details: nil))
            }
          }
        }
      } else { result(FlutterMethodNotImplemented) }
    }
  }
}
