//
//  ContentView.swift
//  jump-paypay Watch App
//
//  Created by yomi4486 on 2026/01/14.
//

import SwiftUI
import AVFoundation
import CoreMotion

struct ContentView: View {
    @StateObject private var motionManager = MotionManager()
    @State private var jumpCount = 0
    
    var body: some View {
        VStack {
            Image(systemName: "arrow.up")
                .imageScale(.large)
                .foregroundStyle(.tint)
            Text("Jump Count: \(jumpCount)")
                .font(.headline)
            Text(motionManager.isJumping ? "Jumping!" : "Ready")
                .foregroundStyle(motionManager.isJumping ? .green : .gray)
        }
        .padding()
        .onChange(of: motionManager.jumpDetected) { _, newValue in
            if newValue {
                jumpCount += 1
                playJumpSound()
            }
        }
        .onAppear {
            motionManager.startMotionUpdates()
        }
        .onDisappear {
            motionManager.stopMotionUpdates()
        }
    }
}

class MotionManager: NSObject, ObservableObject {
    @Published var isJumping = false
    @Published var jumpDetected = false
    
    private let motionManager = CMMotionManager()
    private var lastJumpTime: Date = Date()
    private let jumpDebounceInterval: TimeInterval = 0.5
    private let jumpThreshold: Double = 1.2
    
    override init() {
        super.init()
        if motionManager.isAccelerometerAvailable {
            motionManager.accelerometerUpdateInterval = 0.05
        }
    }
    
    func startMotionUpdates() {
        guard motionManager.isAccelerometerAvailable else { return }
        
        let operationQueue = OperationQueue()
        motionManager.startAccelerometerUpdates(to: operationQueue) { [weak self] data, error in
            guard let self = self, let acceleration = data?.acceleration else { return }
            
            DispatchQueue.main.async {
                let totalAcceleration = sqrt(
                    acceleration.x * acceleration.x +
                    acceleration.y * acceleration.y +
                    acceleration.z * acceleration.z
                )
                
                self.isJumping = totalAcceleration > self.jumpThreshold
                
                // Jump detection with debounce
                if self.isJumping && Date().timeIntervalSince(self.lastJumpTime) > self.jumpDebounceInterval {
                    self.jumpDetected = true
                    self.lastJumpTime = Date()
                    
                    // Reset jump detected flag
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        self.jumpDetected = false
                    }
                }
            }
        }
    }
    
    func stopMotionUpdates() {
        motionManager.stopAccelerometerUpdates()
    }
}

class SoundPlayer {
    static let shared = SoundPlayer()
    
    private var audioPlayers: [AVAudioPlayer] = []
    private let playersQueue = DispatchQueue(label: "com.soundplayer.queue")
    
    init() {
        setupAudioSession()
    }
    
    private func setupAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Error setting up audio session: \(error)")
        }
    }
    
    func playJumpSound() {
        guard let soundURL = Bundle.main.url(forResource: "paypay", withExtension: "m4a") else {
            print("Sound file not found")
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.playSound(from: soundURL)
        }
    }
    
    private func playSound(from url: URL) {
        do {
            let audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer.volume = 1.0
            audioPlayer.play()
            
            playersQueue.async { [weak self] in
                self?.audioPlayers.append(audioPlayer)
                
                // 再生時間後にプレイヤーを削除
                let duration = audioPlayer.duration
                DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.5) {
                    self?.playersQueue.async {
                        if let index = self?.audioPlayers.firstIndex(where: { $0 === audioPlayer }) {
                            self?.audioPlayers.remove(at: index)
                        }
                    }
                }
            }
        } catch {
            print("Error playing sound: \(error)")
        }
    }
}

// グローバル関数でアクセスしやすくする
func playJumpSound() {
    SoundPlayer.shared.playJumpSound()
}

#Preview {
    ContentView()
}
