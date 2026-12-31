import Foundation
import SwiftUI
import UIKit
import Darwin
import AVFoundation
import CoreHaptics
import CoreMotion
import CoreNFC
import LocalAuthentication
import Metal

struct HardwareSnapshot {
    let maximumRefreshRate: Int?
    let pixelResolution: String
    let pointResolution: String
    let screenScale: String
    let brightnessPercent: Int?
    let physicalMemory: Int64
    let activeProcessorCount: Int
    let gpuName: String
    let gpuUsesUnifiedMemory: Bool?
    let gpuMemoryBudget: Int64?
    let cameraFeatures: [String]
    let microphoneAvailable: Bool
    let accelerometerAvailable: Bool
    let gyroscopeAvailable: Bool
    let magnetometerAvailable: Bool
    let hapticsAvailable: Bool
    let biometricDescription: String
    let nfcAvailable: Bool
    let accessibilityStatuses: [String]

    static let loading = HardwareSnapshot(
        maximumRefreshRate: nil,
        pixelResolution: "讀取中",
        pointResolution: "讀取中",
        screenScale: "讀取中",
        brightnessPercent: nil,
        physicalMemory: 0,
        activeProcessorCount: 0,
        gpuName: "讀取中",
        gpuUsesUnifiedMemory: nil,
        gpuMemoryBudget: nil,
        cameraFeatures: [],
        microphoneAvailable: false,
        accelerometerAvailable: false,
        gyroscopeAvailable: false,
        magnetometerAvailable: false,
        hapticsAvailable: false,
        biometricDescription: "讀取中",
        nfcAvailable: false,
        accessibilityStatuses: []
    )

    @MainActor
    static func read() -> HardwareSnapshot {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let activeScene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        let screen = activeScene?.screen
        let bounds = screen?.bounds ?? .zero
        let nativeBounds = screen?.nativeBounds ?? .zero
        let gpu = MTLCreateSystemDefaultDevice()
        let motion = CMMotionManager()

        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [
                .builtInWideAngleCamera,
                .builtInUltraWideCamera,
                .builtInTelephotoCamera,
                .builtInDualCamera,
                .builtInDualWideCamera,
                .builtInTripleCamera,
                .builtInTrueDepthCamera,
                .builtInLiDARDepthCamera
            ],
            mediaType: .video,
            position: .unspecified
        )
        let cameraFeatures = Set(discovery.devices.map { device -> String in
            let position = device.position == .front ? "前置" : (device.position == .back ? "後置" : "外接")
            let type: String
            switch device.deviceType {
            case .builtInWideAngleCamera: type = "廣角相機"
            case .builtInUltraWideCamera: type = "超廣角相機"
            case .builtInTelephotoCamera: type = "望遠相機"
            case .builtInDualCamera: type = "雙鏡頭相機"
            case .builtInDualWideCamera: type = "雙廣角相機"
            case .builtInTripleCamera: type = "三鏡頭相機"
            case .builtInTrueDepthCamera: type = "TrueDepth 相機"
            case .builtInLiDARDepthCamera: type = "LiDAR 深度相機"
            default: type = "擷取裝置"
            }
            return "\(position)\(type)"
        }).sorted()
        let microphoneDiscovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone],
            mediaType: .audio,
            position: .unspecified
        )

        let localAuth = LAContext()
        var authError: NSError?
        let biometryUsable = localAuth.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError)
        let biometricName: String
        switch localAuth.biometryType {
        case .faceID: biometricName = "Face ID"
        case .touchID: biometricName = "Touch ID"
        case .opticID: biometricName = "Optic ID"
        case .none: biometricName = "無"
        @unknown default: biometricName = "未知"
        }
        let biometricDescription: String
        if localAuth.biometryType == .none {
            biometricDescription = "未提供生物辨識"
        } else if biometryUsable {
            biometricDescription = "\(biometricName) 可用"
        } else if (authError as? LAError)?.code == .biometryNotEnrolled {
            biometricDescription = "\(biometricName) 尚未設定"
        } else {
            biometricDescription = "\(biometricName) 目前不可用"
        }

        let accessibilityStatuses = [
            ("VoiceOver", UIAccessibility.isVoiceOverRunning),
            ("減少動態效果", UIAccessibility.isReduceMotionEnabled),
            ("AssistiveTouch", UIAccessibility.isAssistiveTouchRunning),
            ("切換控制", UIAccessibility.isSwitchControlRunning),
            ("粗體文字", UIAccessibility.isBoldTextEnabled),
            ("增加對比", UIAccessibility.isDarkerSystemColorsEnabled),
            ("灰階／色彩濾鏡", UIAccessibility.isGrayscaleEnabled),
            ("減少透明度", UIAccessibility.isReduceTransparencyEnabled),
            ("反轉顏色", UIAccessibility.isInvertColorsEnabled),
            ("單聲道音訊", UIAccessibility.isMonoAudioEnabled),
            ("朗讀螢幕", UIAccessibility.isSpeakScreenEnabled),
            ("朗讀所選內容", UIAccessibility.isSpeakSelectionEnabled),
            ("不用顏色區分", UIAccessibility.shouldDifferentiateWithoutColor),
            ("按鈕形狀", UIAccessibility.buttonShapesEnabled)
        ].map { "\($0.0)：\($0.1 ? "開" : "關")" }

        return HardwareSnapshot(
            maximumRefreshRate: screen?.maximumFramesPerSecond,
            pixelResolution: nativeBounds.isEmpty ? "無法讀取" : "\(Int(nativeBounds.width)) × \(Int(nativeBounds.height)) px",
            pointResolution: bounds.isEmpty ? "無法讀取" : "\(Int(bounds.width)) × \(Int(bounds.height)) pt",
            screenScale: screen.map { String(format: "%.1f×", $0.nativeScale) } ?? "無法讀取",
            brightnessPercent: screen.map { Int(($0.brightness * 100).rounded()) },
            physicalMemory: Int64(clamping: ProcessInfo.processInfo.physicalMemory),
            activeProcessorCount: ProcessInfo.processInfo.activeProcessorCount,
            gpuName: gpu?.name ?? "無法讀取",
            gpuUsesUnifiedMemory: gpu?.hasUnifiedMemory,
            gpuMemoryBudget: gpu.map { Int64(clamping: $0.recommendedMaxWorkingSetSize) },
            cameraFeatures: cameraFeatures,
            microphoneAvailable: !microphoneDiscovery.devices.isEmpty,
            accelerometerAvailable: motion.isAccelerometerAvailable,
            gyroscopeAvailable: motion.isGyroAvailable,
            magnetometerAvailable: motion.isMagnetometerAvailable,
            hapticsAvailable: CHHapticEngine.capabilitiesForHardware().supportsHaptics,
            biometricDescription: biometricDescription,
            nfcAvailable: NFCNDEFReaderSession.readingAvailable,
            accessibilityStatuses: accessibilityStatuses
        )
    }
}

struct DeviceSnapshot {
    let deviceModel: String
    let operatingSystem: String
    let batteryLevel: Float?
    let batteryState: String
    let storage: Int64?
    let totalStorage: Int64?
    let memory: Int64?
    let processCPUTime: TimeInterval?
    let lowPowerModeEnabled: Bool
    let systemUptime: TimeInterval
    let thermalState: String
    let thermalColor: Color
    let updatedAt: Date

    static let loading = DeviceSnapshot(
        deviceModel: "讀取中",
        operatingSystem: "讀取中",
        batteryLevel: nil,
        batteryState: "讀取中",
        storage: nil,
        totalStorage: nil,
        memory: nil,
        processCPUTime: nil,
        lowPowerModeEnabled: false,
        systemUptime: 0,
        thermalState: "讀取中",
        thermalColor: .gray,
        updatedAt: Date()
    )

    static func read() -> DeviceSnapshot {
        let device = UIDevice.current
        let deviceModel = "\(device.localizedModel)（\(machineIdentifier())）"
        let operatingSystem = "\(device.systemName) \(device.systemVersion)"
        device.isBatteryMonitoringEnabled = true
        let level = device.batteryLevel >= 0 ? device.batteryLevel : nil
        let batteryState: String
        switch device.batteryState {
        case .charging: batteryState = "正在充電"
        case .full: batteryState = "已充滿"
        case .unplugged: batteryState = "未充電"
        case .unknown: batteryState = "狀態未知"
        @unknown default: batteryState = "狀態未知"
        }

        let values = try? URL(fileURLWithPath: NSHomeDirectory())
            .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey])
        let storage = values?.volumeAvailableCapacityForImportantUsage
        let totalStorage = values?.volumeTotalCapacity.map(Int64.init)
        let processInfo = ProcessInfo.processInfo

        let thermal: String
        let color: Color
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: thermal = "正常"; color = .green
        case .fair: thermal = "稍微偏熱"; color = .yellow
        case .serious: thermal = "過熱"; color = .orange
        case .critical: thermal = "嚴重過熱"; color = .red
        @unknown default: thermal = "未知"; color = .gray
        }

        return DeviceSnapshot(
            deviceModel: deviceModel,
            operatingSystem: operatingSystem,
            batteryLevel: level,
            batteryState: batteryState,
            storage: storage,
            totalStorage: totalStorage,
            memory: currentMemoryUsage(),
            processCPUTime: currentProcessCPUTime(),
            lowPowerModeEnabled: processInfo.isLowPowerModeEnabled,
            systemUptime: processInfo.systemUptime,
            thermalState: thermal,
            thermalColor: color,
            updatedAt: Date()
        )
    }

    private static func machineIdentifier() -> String {
        var size = 0
        guard sysctlbyname("hw.machine", nil, &size, nil, 0) == 0, size > 0 else {
            return UIDevice.current.model
        }
        var machine = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.machine", &machine, &size, nil, 0) == 0 else {
            return UIDevice.current.model
        }
        return String(cString: machine)
    }

    private static func currentMemoryUsage() -> Int64? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), rebound, &count)
            }
        }
        return result == KERN_SUCCESS ? Int64(info.phys_footprint) : nil
    }

    private static func currentProcessCPUTime() -> TimeInterval? {
        var usage = rusage()
        guard getrusage(RUSAGE_SELF, &usage) == 0 else { return nil }
        let userTime = Double(usage.ru_utime.tv_sec) + Double(usage.ru_utime.tv_usec) / 1_000_000
        let systemTime = Double(usage.ru_stime.tv_sec) + Double(usage.ru_stime.tv_usec) / 1_000_000
        return userTime + systemTime
    }
}
