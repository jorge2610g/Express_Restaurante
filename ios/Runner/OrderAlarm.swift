import AVFoundation
import Flutter
import UIKit

/// Sonido de pedido nuevo, mismo canal que `OrderAlarm.kt` en Android. La sesión es de
/// reproducción para que suene aunque el interruptor de silencio esté puesto, con la app
/// abierta. iOS no deja que una app suba el volumen del teléfono.
final class OrderAlarm: NSObject, AVAudioPlayerDelegate {
  private let channel: FlutterMethodChannel
  private var player: AVAudioPlayer?

  /// Nombre fijo que el servidor pone en el aviso de pedido nuevo (app cerrada). No va en el
  /// paquete: iOS lo busca en Library/Sounds, donde se copia el sonido que eligió el local.
  static let pushSound = "pedido_aviso.caf"

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "express_restaurante/alarma", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(nil) }
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "play":
        do {
          try self.play(
            args?["sound"] as? String ?? "campanas", loop: args?["loop"] as? Bool ?? false)
          result(true)
        } catch {
          self.stop()
          result(FlutterError(code: "sonido", message: error.localizedDescription, details: nil))
        }
      case "stop":
        self.stop()
        result(true)
      case "avisoSonido":
        do {
          try self.setPushSound(args?["sound"] as? String)
          result(true)
        } catch {
          result(FlutterError(code: "sonido", message: error.localizedDescription, details: nil))
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    // Al volver a la app, iOS puede haber dejado la alarma en pausa.
    NotificationCenter.default.addObserver(
      self, selector: #selector(resume),
      name: UIApplication.didBecomeActiveNotification, object: nil)
  }

  private func url(_ sound: String) throws -> URL {
    guard let url = Bundle.main.url(forResource: "pedido_\(sound)", withExtension: "caf") else {
      throw NSError(
        domain: "express.alarma", code: 1,
        userInfo: [NSLocalizedDescriptionKey: "No está el sonido \(sound)"])
    }
    return url
  }

  private func play(_ sound: String, loop: Bool) throws {
    stop()
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.playback, mode: .default)
    try session.setActive(true)
    let next = try AVAudioPlayer(contentsOf: try url(sound))
    next.numberOfLoops = loop ? -1 : 0
    next.delegate = self
    player = next
    next.play()
  }

  private func stop() {
    guard let current = player else { return }
    current.stop()
    player = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  @objc private func resume() {
    guard let current = player, current.numberOfLoops < 0, !current.isPlaying else { return }
    try? AVAudioSession.sharedInstance().setActive(true)
    current.play()
  }

  func audioPlayerDidFinishPlaying(_ finished: AVAudioPlayer, successfully flag: Bool) {
    if finished === player { stop() }
  }

  /// `nil` = sin sonido propio: el aviso suena con el de siempre del iPhone.
  private func setPushSound(_ sound: String?) throws {
    let files = FileManager.default
    let folder = try files.url(
      for: .libraryDirectory, in: .userDomainMask, appropriateFor: nil, create: true
    ).appendingPathComponent("Sounds", isDirectory: true)
    try files.createDirectory(at: folder, withIntermediateDirectories: true)
    let target = folder.appendingPathComponent(OrderAlarm.pushSound)
    if files.fileExists(atPath: target.path) { try files.removeItem(at: target) }
    if let sound = sound { try files.copyItem(at: try url(sound), to: target) }
  }
}
