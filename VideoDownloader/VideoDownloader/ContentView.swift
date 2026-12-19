import SwiftUI
import Photos
import AVFoundation

struct ContentView: View {
    @State private var urlText = ""
    @State private var status = "Drop a link"
    @State private var progress: Double = 0
    @State private var isDownloading = false

    var body: some View {
        VStack(spacing: 24) {
            Text("Video Downloader")
                .font(.largeTitle.bold())

            TextField("https://...", text: $urlText)
                .textFieldStyle(.roundedBorder)
                .autocapitalization(.none)
                .disableAutocorrection(true)
                .padding(.horizontal)

            Button(action: startDownload) {
                Text(isDownloading ? "Downloading…" : "Download")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(isDownloading ? Color.gray : Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .disabled(isDownloading || urlText.isEmpty)
            .padding(.horizontal)

            if isDownloading {
                ProgressView(value: progress)
                    .padding(.horizontal)
            }

            Text(status)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding()
        }
        .padding()
    }

    func startDownload() {
        let raw = urlText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: raw),
              url.scheme == "http" || url.scheme == "https" else {
            status = "Bad link"
            return
        }

        isDownloading = true
        progress = 0
        status = "Starting…"

        if raw.contains("tiktok.com") {
            resolveTikTok(urlString: raw)
        } else {
            downloadAndSave(url: url)
        }
    }

    func resolveTikTok(urlString: String) {
        status = "Resolving TikTok…"
        guard let encoded = urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let apiURL = URL(string: "https://www.tikwm.com/api/?url=\(encoded)") else {
            isDownloading = false
            status = "Bad resolve URL"
            return
        }

        var request = URLRequest(url: apiURL)
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        URLSession.shared.dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                if let error = error {
                    self.isDownloading = false
                    self.status = "Resolve failed: \(error.localizedDescription)"
                    return
                }
                guard let data = data else {
                    self.isDownloading = false
                    self.status = "No data from resolver"
                    return
                }

                do {
                    guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let dataObj = json["data"] as? [String: Any],
                          let play = dataObj["play"] as? String,
                          let videoURL = URL(string: play) else {
                        self.isDownloading = false
                        self.status = "Could not extract video"
                        return
                    }
                    self.status = "Got direct link"
                    self.downloadAndSave(url: videoURL)
                } catch {
                    self.isDownloading = false
                    self.status = "Parse error"
                }
            }
        }.resume()
    }

    func downloadAndSave(url: URL) {
        var request = URLRequest(url: url)
        request.timeoutInterval = 60

        let task = URLSession.shared.downloadTask(with: request) { localURL, response, error in
            DispatchQueue.main.async {
                if let error = error {
                    self.isDownloading = false
                    self.status = "Download failed: \(error.localizedDescription)"
                    return
                }
                guard let localURL = localURL else {
                    self.isDownloading = false
                    self.status = "No file received"
                    return
                }

                self.status = "Trying every conversion method…"
                self.convertToMP4EveryMethod(inputURL: localURL) { mp4URL in
                    if let mp4URL = mp4URL {
                        self.saveToPhotos(url: mp4URL)
                    } else {
                        // last ditch: try saving original anyway
                        self.status = "All converts failed, trying original"
                        self.saveToPhotos(url: localURL)
                    }
                }
            }
        }
        task.resume()
    }

    func convertToMP4EveryMethod(inputURL: URL, completion: @escaping (URL?) -> Void) {
        let presets = [
            AVAssetExportPresetHighestQuality,
            AVAssetExportPreset1920x1080,
            AVAssetExportPreset1280x720,
            AVAssetExportPresetMediumQuality,
            AVAssetExportPresetLowQuality,
            AVAssetExportPresetPassthrough
        ]

        tryNextPreset(presets: presets, index: 0, inputURL: inputURL, completion: completion)
    }

    func tryNextPreset(presets: [String], index: Int, inputURL: URL, completion: @escaping (URL?) -> Void) {
        guard index < presets.count else {
            completion(nil)
            return
        }

        let preset = presets[index]
        let asset = AVAsset(url: inputURL)

        guard let exportSession = AVAssetExportSession(asset: asset, presetName: preset) else {
            tryNextPreset(presets: presets, index: index + 1, inputURL: inputURL, completion: completion)
            return
        }

        let outputURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4
        exportSession.shouldOptimizeForNetworkUse = true

        exportSession.exportAsynchronously {
            DispatchQueue.main.async {
                if exportSession.status == .completed {
                    completion(outputURL)
                } else {
                    self.tryNextPreset(presets: presets, index: index + 1, inputURL: inputURL, completion: completion)
                }
            }
        }
    }

    func saveToPhotos(url: URL) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { auth in
            DispatchQueue.main.async {
                guard auth == .authorized || auth == .limited else {
                    self.isDownloading = false
                    self.status = "Photos access denied"
                    return
                }
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
                }) { success, err in
                    DispatchQueue.main.async {
                        self.isDownloading = false
                        self.status = success ? "Saved to Photos" : "Save failed"
                    }
                }
            }
        }
    }
}
