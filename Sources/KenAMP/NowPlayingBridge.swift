import Foundation
import MediaPlayer
import UIKit
import WebKit

/// The shell claims the system Now Playing spot itself, instead of
/// leaving it to the web page's Media Session handling, which iOS holds
/// loosely for web views (the Dynamic Island and lock screen entry can
/// drop while web audio keeps playing).
///
/// The page posts its state through the "kenamp" script message handler
/// (see window.kenampNative and __kenampNpPost in the KenAMP page; in
/// any other browser that code does nothing). The shell writes that
/// state into MPNowPlayingInfoCenter and routes lock screen, Control
/// Center and AirPods commands from MPRemoteCommandCenter back into the
/// page. Playback itself stays in the page, untouched.
final class NowPlayingBridge: NSObject, WKScriptMessageHandler {

    weak var webView: WKWebView?
    private var artwork: MPMediaItemArtwork?
    private var artworkURL: String = ""

    func attach(to configuration: WKWebViewConfiguration) {
        configuration.userContentController.add(self, name: "kenamp")
    }

    func installRemoteCommands() {
        UIApplication.shared.beginReceivingRemoteControlEvents()
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            self?.send("play")
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            self?.send("pause")
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            self?.send("toggle")
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            self?.send("next")
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            self?.send("prev")
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let positionEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            self?.sendSeek(positionEvent.positionTime)
            return .success
        }
    }

    private func send(_ command: String) {
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript("window.kenampNative&&window.kenampNative.\(command)()")
        }
    }

    private func sendSeek(_ seconds: Double) {
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript("window.kenampNative&&window.kenampNative.seekTo(\(seconds))")
        }
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.name == "kenamp",
              let body = message.body as? [String: Any] else { return }
        let center = MPNowPlayingInfoCenter.default()
        guard (body["hasTrack"] as? Bool) == true else {
            center.nowPlayingInfo = nil
            artwork = nil
            artworkURL = ""
            return
        }

        var info: [String: Any] = [:]
        info[MPMediaItemPropertyTitle] = body["title"] as? String ?? "KenAMP"
        info[MPMediaItemPropertyArtist] = body["artist"] as? String ?? ""
        info[MPMediaItemPropertyAlbumTitle] = body["album"] as? String ?? ""
        let playing = (body["playing"] as? Bool) ?? false
        info[MPNowPlayingInfoPropertyPlaybackRate] = playing ? 1.0 : 0.0
        let live = (body["live"] as? Bool) ?? false
        info[MPNowPlayingInfoPropertyIsLiveStream] = live
        if !live {
            if let duration = body["duration"] as? Double, duration > 0 {
                info[MPMediaItemPropertyPlaybackDuration] = duration
            }
            if let current = body["currentTime"] as? Double {
                info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = current
            }
        }
        if let artwork {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        center.nowPlayingInfo = info

        let postedURL = body["artwork"] as? String ?? ""
        if postedURL.isEmpty {
            artwork = nil
            artworkURL = ""
        } else if postedURL != artworkURL, let url = URL(string: postedURL) {
            // New track: drop the old art now so the previous song's cover
            // never shows against this song's title, then fetch the new one.
            artwork = nil
            artworkURL = postedURL
            URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
                guard let data, let image = UIImage(data: data) else { return }
                let fetched = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                DispatchQueue.main.async {
                    guard let self, self.artworkURL == postedURL else { return }
                    self.artwork = fetched
                    guard var current = center.nowPlayingInfo else { return }
                    current[MPMediaItemPropertyArtwork] = fetched
                    center.nowPlayingInfo = current
                }
            }.resume()
        }
    }
}
