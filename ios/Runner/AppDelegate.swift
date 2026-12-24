import AVFoundation
import Flutter
import MultipeerConnectivity
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  lazy var flutterEngine = FlutterEngine(name: "main")
  private var bgmPlayer: AVAudioPlayer?
  private var currentBgmAsset: String?
  private var sfxPlayers: [AVAudioPlayer] = []

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    flutterEngine.run()
    GeneratedPluginRegistrant.register(with: flutterEngine)
    setupAudioChannel(engine: flutterEngine)
    setupPrefsChannel(engine: flutterEngine)
    setupMultipeerChannel(engine: flutterEngine)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private var multipeerHelper: MultipeerHelper?

  func setupMultipeerChannel(engine: FlutterEngine) {
    let channel = FlutterMethodChannel(
      name: "garcon_panique_terrasse/multipeer",
      binaryMessenger: engine.binaryMessenger
    )
    let helper = MultipeerHelper(channel: channel)
    multipeerHelper = helper

    channel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "startDiscovery":
        helper.startDiscovery()
        result(nil)
      case "connectToPeer":
        let id = args?["id"] as? String ?? ""
        helper.connectToPeer(id: id)
        result(nil)
      case "sendData":
        let payload = args?["data"] as? String ?? ""
        helper.send(payload)
        result(nil)
      case "disconnect":
        helper.disconnect()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func setupPrefsChannel(engine: FlutterEngine) {
    let channel = FlutterMethodChannel(
      name: "garcon_panique_terrasse/prefs",
      binaryMessenger: engine.binaryMessenger
    )
    channel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any]
      let key = args?["key"] as? String ?? ""
      let defaults = UserDefaults.standard
      switch call.method {
      case "getBool":
        result(defaults.object(forKey: key) as? Bool)
      case "setBool":
        let val = args?["value"] as? Bool ?? false
        defaults.set(val, forKey: key)
        result(nil)
      case "getInt":
        result(defaults.object(forKey: key) as? Int)
      case "setInt":
        let val = args?["value"] as? Int ?? 0
        defaults.set(val, forKey: key)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func setupAudioChannel(engine: FlutterEngine) {
    let channel = FlutterMethodChannel(
      name: "garcon_panique_terrasse/audio",
      binaryMessenger: engine.binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "playBgm":
        let asset = args?["asset"] as? String ?? "assets/audio/bistro_loop.wav"
        let volume = (args?["volume"] as? NSNumber)?.floatValue ?? 0.24
        self.playBgm(asset: asset, volume: volume, engine: engine)
        result(nil)
      case "pauseBgm":
        self.bgmPlayer?.pause()
        result(nil)
      case "playSfx":
        let asset = args?["asset"] as? String ?? ""
        let volume = (args?["volume"] as? NSNumber)?.floatValue ?? 0.45
        self.playSfx(asset: asset, volume: volume)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func assetURL(for asset: String) -> URL? {
    let fwPath = Bundle.main.bundlePath + "/Frameworks/App.framework/flutter_assets/" + asset
    if FileManager.default.fileExists(atPath: fwPath) {
      return URL(fileURLWithPath: fwPath)
    }
    let key = FlutterDartProject.lookupKey(forAsset: asset)
    return Bundle.main.url(forResource: key, withExtension: nil)
  }

  private func playBgm(asset: String, volume: Float, engine: FlutterEngine) {
    try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
    try? AVAudioSession.sharedInstance().setActive(true)
    if let player = bgmPlayer, currentBgmAsset == asset {
      player.volume = volume
      if !player.isPlaying { player.play() }
      return
    }
    bgmPlayer?.stop()
    bgmPlayer = nil
    guard let url = assetURL(for: asset),
          let player = try? AVAudioPlayer(contentsOf: url) else {
      NSLog("GARCON AUDIO ERROR: Could not load BGM asset %@", asset)
      return
    }
    player.numberOfLoops = -1
    player.volume = volume
    player.prepareToPlay()
    player.play()
    bgmPlayer = player
    currentBgmAsset = asset
  }

  private func playSfx(asset: String, volume: Float) {
    try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
    try? AVAudioSession.sharedInstance().setActive(true)
    guard let url = assetURL(for: asset),
          let player = try? AVAudioPlayer(contentsOf: url) else {
      NSLog("GARCON AUDIO ERROR: Could not load SFX asset %@", asset)
      return
    }
    player.volume = volume
    player.prepareToPlay()
    player.play()
    sfxPlayers.removeAll { !$0.isPlaying }
    sfxPlayers.append(player)
  }
}

@objc class MultipeerHelper: NSObject, MCSessionDelegate, MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate {
  private let serviceType = "garconterrasse"
  private let peerID = MCPeerID(displayName: UIDevice.current.name)
  private lazy var session: MCSession = {
    let s = MCSession(peer: peerID, securityIdentity: nil, encryptionPreference: .none)
    s.delegate = self
    return s
  }()
  private var advertiser: MCNearbyServiceAdvertiser?
  private var browser: MCNearbyServiceBrowser?
  private var discoveredPeers: [String: MCPeerID] = [:]
  private let channel: FlutterMethodChannel

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
  }

  func startDiscovery() {
    disconnect()
    advertiser = MCNearbyServiceAdvertiser(peer: peerID, discoveryInfo: nil, serviceType: serviceType)
    advertiser?.delegate = self
    advertiser?.startAdvertisingPeer()

    browser = MCNearbyServiceBrowser(peer: peerID, serviceType: serviceType)
    browser?.delegate = self
    browser?.startBrowsingForPeers()
  }

  func connectToPeer(id: String) {
    guard let target = discoveredPeers[id] else { return }
    browser?.invitePeer(target, to: session, withContext: nil, timeout: 15)
  }

  func send(_ text: String) {
    guard !session.connectedPeers.isEmpty, let data = text.data(using: .utf8) else { return }
    let mode: MCSessionSendDataMode = (text.contains("\"b\":true") || text.contains("\"st\":true")) ? .reliable : .unreliable
    try? session.send(data, toPeers: session.connectedPeers, with: mode)
  }

  func disconnect() {
    advertiser?.stopAdvertisingPeer()
    browser?.stopBrowsingForPeers()
    advertiser = nil
    browser = nil
    discoveredPeers.removeAll()
    session.disconnect()
  }

  private func emitPeers() {
    let list = discoveredPeers.map { ["id": $0.key, "name": $0.value.displayName] }
    DispatchQueue.main.async {
      self.channel.invokeMethod("onPeersChanged", arguments: list)
    }
  }

  func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
    invitationHandler(true, session)
  }

  func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
    discoveredPeers[peerID.displayName] = peerID
    emitPeers()
  }

  func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
    discoveredPeers.removeValue(forKey: peerID.displayName)
    emitPeers()
  }

  func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
    DispatchQueue.main.async {
      if state == .connected {
        self.channel.invokeMethod("onConnected", arguments: ["id": peerID.displayName, "name": peerID.displayName])
      } else if state == .notConnected && session.connectedPeers.isEmpty {
        self.channel.invokeMethod("onDisconnected", arguments: nil)
      }
    }
  }

  func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
    guard let text = String(data: data, encoding: .utf8) else { return }
    DispatchQueue.main.async {
      self.channel.invokeMethod("onDataReceived", arguments: text)
    }
  }

  func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
  func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
  func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

@objc class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    guard let windowScene = scene as? UIWindowScene else { return }
    let appDelegate = UIApplication.shared.delegate as? AppDelegate
    let engine = appDelegate?.flutterEngine ?? FlutterEngine(name: "main")
    if appDelegate == nil {
      engine.run()
      GeneratedPluginRegistrant.register(with: engine)
    }

    let controller = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
    let window = UIWindow(windowScene: windowScene)
    window.rootViewController = controller
    self.window = window
    window.makeKeyAndVisible()
  }
}
