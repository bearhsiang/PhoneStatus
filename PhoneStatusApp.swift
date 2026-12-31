import SwiftUI
import Combine
import Network
import Darwin
import Metal

@main
struct PhoneStatusApp: App {
    var body: some Scene {
        WindowGroup {
            MainTabView()
        }
    }
}

private struct MainTabView: View {
    @StateObject private var model = DashboardModel()
    @Environment(\.scenePhase) private var scenePhase
    private let refresh = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView {
            DashboardView(model: model)
                .tabItem { Label("儀表板", systemImage: "gauge.with.dots.needle.67percent") }

            ProcessPerformanceView(model: model)
                .tabItem { Label("Process", systemImage: "cpu") }

            BenchmarkView(thermalState: model.snapshot.thermalState)
                .tabItem { Label("Benchmark", systemImage: "speedometer") }
        }
        .tint(.teal)
        .onReceive(refresh) { _ in model.update() }
        .onAppear {
            model.refreshHardware()
            model.update()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refreshHardware() }
        }
    }
}

struct DashboardView: View {
    @ObservedObject var model: DashboardModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("裝置概況")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                    Text("資料會在 app 開啟時持續更新")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 4)

                StatusCard(title: "裝置資訊", symbol: "iphone.gen3", tint: .teal) {
                    Text(model.snapshot.deviceModel)
                        .font(.headline)
                    Text(model.snapshot.operatingSystem)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                StatusCard(title: "螢幕", symbol: "display", tint: .indigo) {
                    Text("最高更新率：\(model.hardware.maximumRefreshRate.map { "\($0) Hz" } ?? "讀取中")")
                    Text("原生解析度：\(model.hardware.pixelResolution)")
                    Text("介面尺寸：\(model.hardware.pointResolution) · \(model.hardware.screenScale)")
                    Text("目前亮度：\(model.hardware.brightnessPercent.map { "\($0)%" } ?? "讀取中")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("更新率顯示硬體上限，實際刷新會由系統動態調整。")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                StatusCard(title: "處理器與 GPU", symbol: "cpu", tint: .orange) {
                    Text("可用 CPU 核心：\(model.hardware.activeProcessorCount)")
                    Text("裝置記憶體：\(Self.formatBytes(model.hardware.physicalMemory))")
                    Text("GPU：\(model.hardware.gpuName)")
                    Text("GPU 記憶體架構：\(model.hardware.gpuUsesUnifiedMemory.map { $0 ? "統一記憶體" : "獨立記憶體" } ?? "讀取中")")
                    Text("GPU 建議資源上限：\(model.hardware.gpuMemoryBudget.map(Self.formatBytes) ?? "讀取中")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                StatusCard(title: "感測器與硬體能力", symbol: "sensor.tag.radiowaves.forward", tint: .mint) {
                    Text("相機：\(model.hardware.cameraFeatures.isEmpty ? "未列出" : model.hardware.cameraFeatures.joined(separator: "、"))")
                    Text("麥克風：\(model.hardware.microphoneAvailable ? "可用" : "不可用")")
                    Text("加速度計：\(model.hardware.accelerometerAvailable ? "可用" : "不可用")")
                    Text("陀螺儀：\(model.hardware.gyroscopeAvailable ? "可用" : "不可用")")
                    Text("磁力計：\(model.hardware.magnetometerAvailable ? "可用" : "不可用")")
                    Text("觸覺回饋：\(model.hardware.hapticsAvailable ? "支援" : "不支援")")
                    Text("NFC 讀取：\(model.hardware.nfcAvailable ? "支援" : "不支援")")
                    Text("生物辨識：\(model.hardware.biometricDescription)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                StatusCard(title: "電池", symbol: "battery.100percent", tint: .green) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(model.snapshot.batteryLevel.map { "\(Int($0 * 100))%" } ?? "無法讀取")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                        Text(model.snapshot.batteryState)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if let level = model.snapshot.batteryLevel {
                        ProgressView(value: level).tint(.green)
                    }
                }

                StatusCard(title: "可用儲存空間", symbol: "internaldrive", tint: .blue) {
                    Text(model.snapshot.storage.map(Self.formatBytes) ?? "無法讀取")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                    Text("總容量：\(model.snapshot.totalStorage.map(Self.formatBytes) ?? "讀取中")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                StatusCard(title: "本 app 記憶體", symbol: "memorychip", tint: .purple) {
                    Text(model.snapshot.memory.map(Self.formatBytes) ?? "無法讀取")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                    Text("只顯示本 app 使用量，無法查看其他 app")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                StatusCard(title: "裝置溫度狀態", symbol: "thermometer.medium", tint: model.snapshot.thermalColor) {
                    Text(model.snapshot.thermalState)
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                    Text("iOS 提供系統熱狀態，並非精確溫度")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                StatusCard(title: "電源與系統", symbol: "bolt.batteryblock", tint: .orange) {
                    Text("低耗電模式：\(model.snapshot.lowPowerModeEnabled ? "開啟" : "關閉")")
                    Text("開機時間：\(Self.formatUptime(model.snapshot.systemUptime))")
                }

                StatusCard(title: "輔助使用設定", symbol: "accessibility", tint: .pink) {
                    Text(model.hardware.accessibilityStatuses.isEmpty ? "讀取中" : model.hardware.accessibilityStatuses.joined(separator: " · "))
                        .font(.caption)
                }

                StatusCard(title: "網路", symbol: "network", tint: .cyan) {
                    Text(model.networkDescription)
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                    Text("能力：\(model.networkCapabilities)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("更新時間：\(model.snapshot.updatedAt.formatted(date: .omitted, time: .standard))")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(.primary)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .tint(.teal)
    }

    private static func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private static func formatUptime(_ uptime: TimeInterval) -> String {
        guard uptime > 0 else { return "讀取中" }
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.day, .hour, .minute]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: uptime) ?? "未知"
    }
}

final class DashboardModel: ObservableObject {
    @Published var snapshot = DeviceSnapshot.loading
    @Published var hardware = HardwareSnapshot.loading
    @Published var networkDescription = "檢查中"
    @Published var networkCapabilities = "檢查中"
    @Published var processCPUPercent: Double?

    private let networkMonitor = NWPathMonitor()
    private let networkQueue = DispatchQueue(label: "PhoneStatus.NetworkMonitor")
    private var previousCPUTime: TimeInterval?
    private var previousSampleDate: Date?

    @MainActor
    func refreshHardware() {
        hardware = HardwareSnapshot.read()
    }

    init() {
        networkMonitor.pathUpdateHandler = { [weak self] path in
            var description: String
            if path.status != .satisfied {
                description = "未連線"
            } else if path.usesInterfaceType(.wifi) {
                description = "已連線・Wi‑Fi"
            } else if path.usesInterfaceType(.cellular) {
                description = "已連線・行動網路"
            } else if path.usesInterfaceType(.wiredEthernet) {
                description = "已連線・乙太網路"
            } else {
                description = "已連線"
            }
            if path.isConstrained { description += "・低資料模式" }
            if path.isExpensive { description += "・計費／高成本連線" }
            let capabilities = [
                path.supportsIPv4 ? "IPv4" : nil,
                path.supportsIPv6 ? "IPv6" : nil,
                path.supportsDNS ? "DNS" : nil
            ].compactMap { $0 }.joined(separator: "・")
            DispatchQueue.main.async {
                self?.networkDescription = description
                self?.networkCapabilities = capabilities.isEmpty ? "未提供" : capabilities
            }
        }
        networkMonitor.start(queue: networkQueue)
    }

    func update() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let snapshot = DeviceSnapshot.read()
            DispatchQueue.main.async {
                guard let self else { return }
                if let cpuTime = snapshot.processCPUTime {
                    let sampleDate = Date()
                    if let previousCPUTime = self.previousCPUTime,
                       let previousSampleDate = self.previousSampleDate {
                        let elapsed = sampleDate.timeIntervalSince(previousSampleDate)
                        if elapsed > 0 {
                            self.processCPUPercent = max(0, (cpuTime - previousCPUTime) / elapsed * 100)
                        }
                    }
                    self.previousCPUTime = cpuTime
                    self.previousSampleDate = sampleDate
                }
                self.snapshot = snapshot
            }
        }
    }
}

private struct ProcessPerformanceView: View {
    @ObservedObject var model: DashboardModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Process 效能")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                    Text("目前只能讀取 PhoneStatus 自身的 process")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                StatusCard(title: "CPU 使用率", symbol: "cpu", tint: .orange) {
                    Text(model.processCPUPercent.map { String(format: "%.1f%%", $0) } ?? "取樣中…")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                    Text("以單一核心 100% 為基準，可能超過 100%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                StatusCard(title: "實體記憶體用量", symbol: "memorychip", tint: .purple) {
                    Text(model.snapshot.memory.map(Self.formatBytes) ?? "讀取中…")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                    Text("只包含 PhoneStatus process")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("CPU 數值每兩秒取樣一次；iOS 不允許一般 app 讀取其他 app process 的效能資料。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(.primary)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }

    private static func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

private struct BenchmarkResults {
    let cpuIterationsPerSecond: Double
    let memoryCopyGBPerSecond: Double
    let gpuGFLOPS: Double?
    let gpuError: String?
    let completedAt: Date
    let startedAt: Date
    let startThermal: ProcessInfo.ThermalState
    let endThermal: ProcessInfo.ThermalState
    let previous: BenchmarkBaseline?
}

private struct BenchmarkBaseline: Codable {
    let cpu: Double
    let memory: Double
    let gpu: Double?
}

private struct ThermalSample: Identifiable {
    let id = UUID()
    let elapsed: Double
    let state: ProcessInfo.ThermalState
    let cpuMIPS: Double
    let memoryGBs: Double
    let gpuGFLOPS: Double
}

private final class StressCancellation: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    var isCancelled: Bool {
        lock.lock(); defer { lock.unlock() }
        return cancelled
    }
    func cancel() {
        lock.lock(); cancelled = true; lock.unlock()
    }
}

private final class StressCounters: @unchecked Sendable {
    private let lock = NSLock()
    private var cpuIterations: UInt64 = 0
    private var memoryBytes: UInt64 = 0
    private var gpuOperations: Double = 0
    func addCPU(_ value: UInt64) { lock.lock(); cpuIterations &+= value; lock.unlock() }
    func addMemory(_ value: UInt64) { lock.lock(); memoryBytes &+= value; lock.unlock() }
    func addGPU(_ value: Double) { lock.lock(); gpuOperations += value; lock.unlock() }
    func snapshot() -> (UInt64, UInt64, Double) {
        lock.lock(); defer { lock.unlock() }
        return (cpuIterations, memoryBytes, gpuOperations)
    }
}

private final class GPUStressRunner: @unchecked Sendable {
    private let queue: MTLCommandQueue
    private let pipeline: MTLComputePipelineState
    private let buffer: MTLBuffer
    private let threadCount = 262_144
    private let width: Int

    init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        let source = """
        #include <metal_stdlib>
        using namespace metal;
        kernel void sustainedLoad(device float *values [[buffer(0)]], uint id [[thread_position_in_grid]]) {
            float value = values[id] + float(id) * 0.000001f;
            for (uint i = 0; i < 512; ++i) { value = fma(value, 1.0000001f, 0.0000001f); }
            values[id] = value;
        }
        """
        do {
            let library = try device.makeLibrary(source: source, options: nil)
            guard let function = library.makeFunction(name: "sustainedLoad") else { return nil }
            let pipeline = try device.makeComputePipelineState(function: function)
            guard let buffer = device.makeBuffer(length: threadCount * MemoryLayout<Float>.stride, options: .storageModeShared) else { return nil }
            self.queue = queue
            self.pipeline = pipeline
            self.buffer = buffer
            self.width = min(max(pipeline.threadExecutionWidth, 256), pipeline.maxTotalThreadsPerThreadgroup)
            let values = buffer.contents().bindMemory(to: Float.self, capacity: threadCount)
            for i in 0..<threadCount { values[i] = Float(i % 1024) / 1024 + 1 }
        } catch { return nil }
    }

    func run(untilStopped stop: StressCancellation, counters: StressCounters) {
        let groupSize = MTLSize(width: width, height: 1, depth: 1)
        let groupCount = MTLSize(width: threadCount / width, height: 1, depth: 1)
        let operations = Double(threadCount) * 512 * 2
        while !stop.isCancelled {
            guard let command = queue.makeCommandBuffer(), let encoder = command.makeComputeCommandEncoder() else { return }
            encoder.setComputePipelineState(pipeline)
            encoder.setBuffer(buffer, offset: 0, index: 0)
            encoder.dispatchThreadgroups(groupCount, threadsPerThreadgroup: groupSize)
            encoder.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            guard command.status != .error else { return }
            counters.addGPU(operations)
        }
    }
}

@MainActor
private final class ThermalStressModel: ObservableObject {
    @Published var isRunning = false
    @Published var elapsed = 0.0
    @Published var samples: [ThermalSample] = []
    @Published var finishedAt: Date?
    @Published var gpuAvailable: Bool?
    private var startedAt = 0.0
    private var timer: DispatchSourceTimer?
    private var cancellation: StressCancellation?
    private var counters: StressCounters?
    private var previousCounters: (UInt64, UInt64, Double) = (0, 0, 0)
    private var previousSampleTime = 0.0
    let duration = 120.0

    func start() {
        guard !isRunning else { return }
        isRunning = true
        samples = []
        finishedAt = nil
        elapsed = 0
        startedAt = ProcessInfo.processInfo.systemUptime
        previousCounters = (0, 0, 0)
        previousSampleTime = 0
        recordSample()

        let count = max(2, ProcessInfo.processInfo.activeProcessorCount)
        let stopSignal = StressCancellation()
        let counters = StressCounters()
        cancellation = stopSignal
        self.counters = counters
        for worker in 0..<count {
            DispatchQueue.global(qos: .userInitiated).async {
                var value = UInt64(worker + 1)
                while !stopSignal.isCancelled {
                    for _ in 0..<100_000 {
                        value = value &* 6_364_136_223_846_793_005 &+ 1
                        value ^= value >> 23
                    }
                    counters.addCPU(100_000)
                }
                _ = value
            }
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let byteCount = 32 * 1024 * 1024
            let source = UnsafeMutablePointer<UInt8>.allocate(capacity: byteCount)
            let destination = UnsafeMutablePointer<UInt8>.allocate(capacity: byteCount)
            source.initialize(repeating: 0x5A, count: byteCount)
            destination.initialize(repeating: 0, count: byteCount)
            defer {
                source.deinitialize(count: byteCount); destination.deinitialize(count: byteCount)
                source.deallocate(); destination.deallocate()
            }
            while !stopSignal.isCancelled {
                _ = memcpy(destination, source, byteCount)
                counters.addMemory(UInt64(byteCount * 2))
            }
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let gpu = GPUStressRunner()
            DispatchQueue.main.async { self?.gpuAvailable = gpu != nil }
            gpu?.run(untilStopped: stopSignal, counters: counters)
        }

        let source = DispatchSource.makeTimerSource(queue: .main)
        source.schedule(deadline: .now() + 1, repeating: 1)
        source.setEventHandler { [weak self] in
            guard let self else { return }
            self.elapsed = ProcessInfo.processInfo.systemUptime - self.startedAt
            self.recordSample()
            if self.elapsed >= self.duration { self.stop() }
        }
        timer = source
        source.resume()
    }

    func stop() {
        guard isRunning else { return }
        elapsed = min(ProcessInfo.processInfo.systemUptime - startedAt, duration)
        recordSample()
        cancellation?.cancel()
        cancellation = nil
        timer?.cancel()
        timer = nil
        isRunning = false
        finishedAt = Date()
    }

    private func recordSample() {
        let time = min(ProcessInfo.processInfo.systemUptime - startedAt, duration)
        let state = ProcessInfo.processInfo.thermalState
        if let last = samples.last, last.elapsed == time { return }
        let current = counters?.snapshot() ?? (0, 0, 0)
        let interval = max(time - previousSampleTime, 0.001)
        let sample = ThermalSample(
            elapsed: time,
            state: state,
            cpuMIPS: Double(current.0 &- previousCounters.0) / interval / 1_000_000,
            memoryGBs: Double(current.1 &- previousCounters.1) / interval / 1_000_000_000,
            gpuGFLOPS: (current.2 - previousCounters.2) / interval / 1_000_000_000
        )
        samples.append(sample)
        previousCounters = current
        previousSampleTime = time
    }
}

@MainActor
private final class BenchmarkModel: ObservableObject {
    @Published var isRunning = false
    @Published var status = "測試會在本機執行，約需 4 秒。"
    @Published var results: BenchmarkResults?
    @Published var errorMessage: String?
    @Published var stageIndex = 0
    @Published var elapsed = 0.0
    private var startUptime = 0.0
    private var startThermal = ProcessInfo.processInfo.thermalState
    private var monitor: DispatchSourceTimer?

    func run() {
        guard !isRunning else { return }
        isRunning = true
        errorMessage = nil
        results = nil
        stageIndex = 0
        elapsed = 0
        startUptime = ProcessInfo.processInfo.systemUptime
        startThermal = ProcessInfo.processInfo.thermalState
        let runStartedAt = Date()
        let runStartThermal = startThermal
        status = "測試 CPU…"
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: 0.25)
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            self.elapsed = ProcessInfo.processInfo.systemUptime - self.startUptime
        }
        monitor = timer
        timer.resume()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let cpu = BenchmarkRunner.measureCPU()
            DispatchQueue.main.async { self?.stageIndex = 1; self?.status = "測試記憶體複製…" }

            let memory = BenchmarkRunner.measureMemoryCopy()
            DispatchQueue.main.async { self?.stageIndex = 2; self?.status = "測試 Metal GPU…" }

            let gpu = BenchmarkRunner.measureGPU()
            let baseline: BenchmarkBaseline? = {
                guard let data = UserDefaults.standard.data(forKey: "benchmark.lastResult") else { return nil }
                return try? JSONDecoder().decode(BenchmarkBaseline.self, from: data)
            }()
            let currentBaseline = BenchmarkBaseline(cpu: cpu.rate, memory: memory, gpu: gpu.rate)
            if let data = try? JSONEncoder().encode(currentBaseline) {
                UserDefaults.standard.set(data, forKey: "benchmark.lastResult")
            }
            let results = BenchmarkResults(
                cpuIterationsPerSecond: cpu.rate,
                memoryCopyGBPerSecond: memory,
                gpuGFLOPS: gpu.rate,
                gpuError: gpu.error,
                completedAt: Date(),
                startedAt: runStartedAt,
                startThermal: runStartThermal,
                endThermal: ProcessInfo.processInfo.thermalState,
                previous: baseline
            )
            DispatchQueue.main.async {
                self?.monitor?.cancel()
                self?.monitor = nil
                self?.results = results
                self?.status = "完成"
                self?.isRunning = false
                self?.elapsed = ProcessInfo.processInfo.systemUptime - (self?.startUptime ?? ProcessInfo.processInfo.systemUptime)
            }
        }
    }
}

private enum BenchmarkRunner {
    private static let sampleDuration: TimeInterval = 1.2

    static func measureCPU() -> (rate: Double, checksum: UInt64) {
        let start = ProcessInfo.processInfo.systemUptime
        var state: UInt64 = 0x1234_5678_9ABC_DEF0
        var iterations: UInt64 = 0

        while ProcessInfo.processInfo.systemUptime - start < sampleDuration {
            for _ in 0..<50_000 {
                state = state &* 6_364_136_223_846_793_005 &+ 1
                state ^= state >> 23
            }
            iterations += 50_000
        }

        let elapsed = max(ProcessInfo.processInfo.systemUptime - start, 0.001)
        return (Double(iterations) / elapsed, state)
    }

    static func measureMemoryCopy() -> Double {
        let byteCount = 16 * 1024 * 1024
        let source = UnsafeMutablePointer<UInt8>.allocate(capacity: byteCount)
        let destination = UnsafeMutablePointer<UInt8>.allocate(capacity: byteCount)
        source.initialize(repeating: 0x5A, count: byteCount)
        destination.initialize(repeating: 0, count: byteCount)
        defer {
            source.deinitialize(count: byteCount)
            destination.deinitialize(count: byteCount)
            source.deallocate()
            destination.deallocate()
        }

        let start = ProcessInfo.processInfo.systemUptime
        var copies = 0
        while ProcessInfo.processInfo.systemUptime - start < sampleDuration {
            _ = memcpy(destination, source, byteCount)
            copies += 1
        }
        let elapsed = max(ProcessInfo.processInfo.systemUptime - start, 0.001)
        let bytesMoved = Double(copies) * Double(byteCount) * 2
        return bytesMoved / elapsed / 1_000_000_000
    }

    static func measureGPU() -> (rate: Double?, error: String?) {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue()
        else { return (nil, "此裝置沒有可用的 Metal GPU。") }

        let source = """
        #include <metal_stdlib>
        using namespace metal;
        kernel void benchmarkKernel(device float *values [[buffer(0)]], uint id [[thread_position_in_grid]]) {
            float value = values[id] + float(id) * 0.000001f;
            for (uint i = 0; i < 128; ++i) {
                value = fma(value, 1.0000001f, 0.0000001f);
            }
            values[id] = value;
        }
        """

        do {
            let library = try device.makeLibrary(source: source, options: nil)
            guard let function = library.makeFunction(name: "benchmarkKernel") else {
                return (nil, "無法建立 Metal 計算核心。")
            }
            let pipeline = try device.makeComputePipelineState(function: function)
            let threadCount = 262_144
            guard let buffer = device.makeBuffer(length: threadCount * MemoryLayout<Float>.stride, options: .storageModeShared) else {
                return (nil, "無法配置 GPU 測試緩衝區。")
            }
            let values = buffer.contents().bindMemory(to: Float.self, capacity: threadCount)
            for index in 0..<threadCount { values[index] = Float(index % 1024) / 1024 + 1 }

            let width = min(max(pipeline.threadExecutionWidth, 256), pipeline.maxTotalThreadsPerThreadgroup)
            let groupSize = MTLSize(width: width, height: 1, depth: 1)
            let groupCount = MTLSize(width: threadCount / width, height: 1, depth: 1)
            let start = ProcessInfo.processInfo.systemUptime
            var dispatches = 0
            while ProcessInfo.processInfo.systemUptime - start < sampleDuration {
                guard let commandBuffer = queue.makeCommandBuffer(),
                      let encoder = commandBuffer.makeComputeCommandEncoder()
                else { return (nil, "無法建立 GPU 命令緩衝區。") }
                encoder.setComputePipelineState(pipeline)
                encoder.setBuffer(buffer, offset: 0, index: 0)
                encoder.dispatchThreadgroups(groupCount, threadsPerThreadgroup: groupSize)
                encoder.endEncoding()
                commandBuffer.commit()
                commandBuffer.waitUntilCompleted()
                if commandBuffer.status == .error {
                    return (nil, commandBuffer.error?.localizedDescription ?? "GPU 測試失敗。")
                }
                dispatches += 1
            }

            let elapsed = max(ProcessInfo.processInfo.systemUptime - start, 0.001)
            let operationsPerDispatch = Double(threadCount) * 128 * 2
            return (operationsPerDispatch * Double(dispatches) / elapsed / 1_000_000_000, nil)
        } catch {
            return (nil, error.localizedDescription)
        }
    }
}

private struct BenchmarkView: View {
    @StateObject private var model = BenchmarkModel()
    @StateObject private var thermalStress = ThermalStressModel()
    let thermalState: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Benchmark")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                    Text("短時間本機測試，不會上傳結果")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                StatusCard(title: "測試前狀態", symbol: "thermometer.medium", tint: .orange) {
                    Text("系統熱狀態：\(thermalState)")
                    Text("CPU、記憶體和 GPU 測試會依序執行，每項約 1.2 秒。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ThermalStressSection(model: thermalStress)

                Button(action: model.run) {
                    Label(model.isRunning ? model.status : "開始 Benchmark", systemImage: model.isRunning ? "hourglass" : "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.isRunning)

                if model.isRunning {
                    BenchmarkActivityView(stage: model.stageIndex, elapsed: model.elapsed)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }

                if let results = model.results {
                    StatusCard(title: "CPU", symbol: "cpu", tint: .orange) {
                        Text(String(format: "%.2f M iterations/s", results.cpuIterationsPerSecond / 1_000_000))
                            .font(.system(size: 25, weight: .bold, design: .rounded))
                        BenchmarkComparison(current: results.cpuIterationsPerSecond, previous: results.previous?.cpu)
                        Text("固定整數運算迴圈的吞吐量")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    StatusCard(title: "記憶體複製", symbol: "memorychip", tint: .purple) {
                        Text(String(format: "%.2f GB/s", results.memoryCopyGBPerSecond))
                            .font(.system(size: 25, weight: .bold, design: .rounded))
                        BenchmarkComparison(current: results.memoryCopyGBPerSecond, previous: results.previous?.memory)
                        Text("16 MiB 緩衝區雙向複製吞吐量")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    StatusCard(title: "Metal GPU", symbol: "square.3.layers.3d", tint: .blue) {
                        if let gpuGFLOPS = results.gpuGFLOPS {
                            Text(String(format: "%.2f GFLOP/s", gpuGFLOPS))
                                .font(.system(size: 25, weight: .bold, design: .rounded))
                            BenchmarkComparison(current: gpuGFLOPS, previous: results.previous?.gpu)
                            Text("GPU 計算核心估算值，不代表圖形遊戲效能")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text(results.gpuError ?? "無法執行 GPU 測試")
                        }
                    }

                    Text("完成時間：\(results.completedAt.formatted(date: .omitted, time: .standard))。分數適合在同一裝置、相同條件下比較；低耗電模式、熱狀態和背景工作都會影響結果。")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ThermalChangeCard(start: results.startThermal, end: results.endThermal, duration: results.completedAt.timeIntervalSince(results.startedAt))
                } else if !model.isRunning {
                    Text(model.status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("Benchmark 只測試 PhoneStatus 自身能執行的 CPU、記憶體和 GPU 工作，不會讀取其他 app 的 process，也不會測量整台裝置的總負載。")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(.primary)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }
}

private struct ThermalStressSection: View {
    @ObservedObject var model: ThermalStressModel
    private var firstRise: ThermalSample? {
        guard model.samples.first?.state == .nominal else { return nil }
        return model.samples.dropFirst().first { $0.state != .nominal }
    }

    var body: some View {
        StatusCard(title: "持續負載熱狀態觀察", symbol: "waveform.path", tint: .red) {
            Text("全核心 CPU、Metal GPU 和記憶體複製同時負載 120 秒，每秒記錄系統熱狀態。可隨時停止。")
                .font(.caption).foregroundStyle(.secondary)

            GPURenderPreview(isRunning: model.isRunning)
                .frame(height: 150)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            Text(model.isRunning ? "即時圖形畫面 + Metal 計算負載" : "圖形預覽會在負載觀察期間動起來")
                .font(.caption2).foregroundStyle(.secondary)

            if !model.samples.isEmpty {
                    ThermalTimelineChart(samples: model.samples, duration: model.duration)
                    .frame(height: 130)
                    .padding(.top, 2)

                HStack(alignment: .firstTextBaseline) {
                    Text("目前：\(ThermalChangeCard.name(model.samples.last?.state ?? .nominal))")
                        .font(.headline)
                    Spacer()
                    Text("\(model.elapsed, specifier: "%.0f") / \(model.duration, specifier: "%.0f") 秒")
                        .font(.system(.caption, design: .monospaced).weight(.medium))
                        .foregroundStyle(.secondary)
                }

                if let firstRise {
                    Label("從正常升到偏暖：\(firstRise.elapsed, specifier: "%.0f") 秒", systemImage: "arrow.up.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.orange)
                } else if !model.isRunning && model.finishedAt != nil {
                    Label("觀察期間未從正常升級", systemImage: "checkmark.circle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.teal)
                } else if model.samples.first?.state != .nominal {
                    Text("開始時已高於正常，將顯示後續級距變化。")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("尚未觀察到熱狀態升級")
                        .font(.caption).foregroundStyle(.secondary)
                }

                if model.samples.count > 1 {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("即時效能吞吐量").font(.subheadline.weight(.semibold))
                        StressMetricPlot(title: "CPU MIPS 估值", unit: "M iter/s", tint: .orange, values: model.samples.map(\.cpuMIPS))
                        StressMetricPlot(title: "記憶體 Throughput", unit: "GB/s", tint: .purple, values: model.samples.map(\.memoryGBs))
                        StressMetricPlot(title: "GPU", unit: "GFLOP/s", tint: .blue, values: model.samples.map(\.gpuGFLOPS))
                        if model.gpuAvailable == false {
                            Text("這台裝置目前沒有可用的 Metal 計算裝置。")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, 3)
                }
            }

            Button {
                if model.isRunning { model.stop() } else { model.start() }
            } label: {
                Label(model.isRunning ? "停止觀察" : "開始 120 秒高負載觀察", systemImage: model.isRunning ? "stop.fill" : "flame.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(model.isRunning ? .secondary : .red)

            Text("圖表顯示 iOS 熱狀態級距（正常、偏暖、高溫、嚴重），不是攝氏溫度。高負載會增加耗電和機身發熱，可隨時停止觀察。")
                .font(.caption2).foregroundStyle(.tertiary)
        }
    }
}

private struct GPURenderPreview: View {
    let isRunning: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: isRunning ? 1.0 / 30.0 : 1.0 / 8.0, paused: false)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)
                context.fill(Path(rect), with: .linearGradient(Gradient(colors: [Color(red: 0.035, green: 0.08, blue: 0.16), Color(red: 0.12, green: 0.05, blue: 0.24)]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
                for index in 0..<72 {
                    let seed = Double(index)
                    let x = (seed * 47.7 + time * (isRunning ? 34 : 9)).truncatingRemainder(dividingBy: max(size.width, 1))
                    let wave = sin(time * (isRunning ? 2.4 : 0.8) + seed * 0.58)
                    let y = size.height * (0.5 + 0.36 * wave)
                    let radius = 1.8 + (1 + cos(time * 1.6 + seed)) * (isRunning ? 3 : 1.4)
                    let orb = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: orb), with: .color(index.isMultiple(of: 3) ? .cyan.opacity(0.8) : .purple.opacity(0.72)))
                }
                var ring = Path()
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                ring.addEllipse(in: CGRect(x: center.x - 31, y: center.y - 31, width: 62, height: 62))
                context.stroke(ring, with: .color(.white.opacity(0.42)), lineWidth: 1)
                let dotAngle = time * (isRunning ? 2.8 : 0.9)
                let dotRect = CGRect(x: center.x + cos(dotAngle) * 31 - 4, y: center.y + sin(dotAngle) * 31 - 4, width: 8, height: 8)
                context.fill(Path(ellipseIn: dotRect), with: .color(.white))
            }
        }
        .overlay(alignment: .bottomLeading) {
            Label("GPU RENDER", systemImage: "sparkles")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.82))
                .padding(12)
        }
        .accessibilityLabel("動畫 GPU 負載預覽")
    }
}

private struct StressMetricPlot: View {
    let title: String
    let unit: String
    let tint: Color
    let values: [Double]
    private var latest: Double { values.last ?? 0 }
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                Spacer()
                Text(String(format: "%.2f %@", latest, unit))
                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(tint)
            }
            GeometryReader { geometry in
                let width = geometry.size.width
                let height = geometry.size.height
                let visible = Array(values.suffix(60))
                let minimum = visible.min() ?? 0
                let maximum = visible.max() ?? 1
                let span = max(maximum - minimum, max(abs(maximum) * 0.05, 0.01))
                Path { path in
                    for (index, value) in visible.enumerated() {
                        let x = visible.count < 2 ? 0 : width * CGFloat(index) / CGFloat(visible.count - 1)
                        let y = height - height * CGFloat((value - minimum) / span)
                        if index == 0 { path.move(to: CGPoint(x: x, y: y)) }
                        else { path.addLine(to: CGPoint(x: x, y: y)) }
                    }
                }
                .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .frame(height: height)
                .background(alignment: .bottom) { Rectangle().fill(tint.opacity(0.09)).frame(height: 1) }
            }
            .frame(height: 28)
        }
    }
}

private struct ThermalTimelineChart: View {
    let samples: [ThermalSample]
    let duration: Double
    private let levels: [ProcessInfo.ThermalState] = [.nominal, .fair, .serious, .critical]

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let left: CGFloat = 48
            let right: CGFloat = 8
            let top: CGFloat = 8
            let bottom: CGFloat = 22
            let plotWidth = max(1, size.width - left - right)
            let plotHeight = max(1, size.height - top - bottom)
            ZStack(alignment: .topLeading) {
                ForEach(0..<4, id: \.self) { index in
                    let y = top + plotHeight * (1 - CGFloat(index) / 3)
                    Path { path in path.move(to: CGPoint(x: left, y: y)); path.addLine(to: CGPoint(x: size.width - right, y: y)) }
                        .stroke(Color.secondary.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    Text(["正常", "偏暖", "高溫", "嚴重"][index])
                        .font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
                        .position(x: 22, y: y)
                }
                if samples.count > 1 {
                    Path { path in
                        for (index, sample) in samples.enumerated() {
                            let x = left + plotWidth * CGFloat(sample.elapsed / duration)
                            let y = top + plotHeight * (1 - CGFloat(level(sample.state)) / 3)
                            if index == 0 { path.move(to: CGPoint(x: x, y: y)) }
                            else { path.addLine(to: CGPoint(x: x, y: y)) }
                        }
                    }
                    .stroke(Color.orange, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                }
                if let last = samples.last {
                    let x = min(size.width - right - 5, left + plotWidth * CGFloat(last.elapsed / duration))
                    let y = top + plotHeight * (1 - CGFloat(level(last.state)) / 3)
                    Circle().fill(Color.orange).frame(width: 9, height: 9).position(x: x, y: y)
                }
                Text("0 秒").font(.system(size: 9)).foregroundStyle(.secondary).position(x: left, y: size.height - 7)
                Text("\(Int(duration)) 秒").font(.system(size: 9)).foregroundStyle(.secondary).position(x: size.width - right - 15, y: size.height - 7)
            }
        }
        .accessibilityLabel("系統熱狀態隨時間變化圖")
    }

    private func level(_ state: ProcessInfo.ThermalState) -> Int {
        switch state { case .nominal: 0; case .fair: 1; case .serious: 2; case .critical: 3; @unknown default: 0 }
    }
}

private struct BenchmarkComparison: View {
    let current: Double
    let previous: Double?
    private var change: Double? { previous.flatMap { $0 > 0 ? (current / $0 - 1) : nil } }
    private var label: String {
        guard let change else { return "首次測試，已建立本機基準" }
        if abs(change) < 0.15 { return "表現穩定，較上次\(change >= 0 ? "提升" : "下降") \(String(format: "%.0f%%", abs(change) * 100))" }
        if change < -0.15 { return "較上次低 \(String(format: "%.0f%%", abs(change) * 100))，建議休息後重測" }
        return "較上次提升 \(String(format: "%.0f%%", change * 100))"
    }
    private var color: Color {
        guard let change else { return .secondary }
        return change < -0.15 ? .orange : .teal
    }
    var body: some View {
        Label(label, systemImage: change.map { $0 < -0.15 ? "arrow.down.right" : "checkmark.circle.fill" } ?? "bookmark")
            .font(.caption.weight(.medium))
            .foregroundStyle(color)
    }
}

private struct BenchmarkActivityView: View {
    let stage: Int
    let elapsed: Double
    private let labels = ["CPU 運算", "記憶體複製", "Metal GPU"]
    private let icons = ["cpu", "memorychip", "square.3.layers.3d"]

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 16) {
                ZStack {
                    let pulse = (sin(t * 3) + 1) / 2
                    Circle().fill(Color.teal.opacity(0.12)).frame(width: 68, height: 68)
                    Circle().stroke(Color.teal.opacity(0.12 + pulse * 0.36), lineWidth: 2)
                        .frame(width: 48 + pulse * 18, height: 48 + pulse * 18)
                    Image(systemName: icons[stage])
                        .font(.system(size: 25, weight: .semibold))
                        .foregroundStyle(.teal)
                        .symbolEffect(.pulse, options: .repeating)
                }
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text(labels[stage]).font(.headline)
                        Spacer()
                        Text(elapsed.formatted(.number.precision(.fractionLength(1))) + " 秒")
                            .font(.system(.caption, design: .monospaced).weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    HStack(alignment: .center, spacing: 4) {
                        ForEach(0..<18, id: \.self) { index in
                            let wave = abs(sin(t * 4 + Double(index) * 0.55))
                            Capsule().fill(Color.teal.opacity(0.42 + wave * 0.58))
                                .frame(maxWidth: .infinity)
                                .frame(height: 5 + wave * 18)
                        }
                    }
                    Text("正在執行短時間負載測試")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(18)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ThermalChangeCard: View {
    let start: ProcessInfo.ThermalState
    let end: ProcessInfo.ThermalState
    let duration: TimeInterval
    private var delta: Int { Self.level(end) - Self.level(start) }
    private var rate: Double { Double(delta) / max(duration / 60, 0.001) }

    var body: some View {
        StatusCard(title: "熱狀態變化", symbol: "thermometer.medium", tint: .orange) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(Self.name(start))  →  \(Self.name(end))")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                Spacer(minLength: 0)
                Text(delta == 0 ? "無變化" : String(format: "%+.1f 級/分", rate))
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(delta > 0 ? .orange : .teal)
            }
            Text("測試前後系統熱狀態的級距變化，依測試時間換算；不是攝氏溫度或實際升溫速度。短測試通常不足以產生明顯級距變化。")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private static func level(_ state: ProcessInfo.ThermalState) -> Int {
        switch state { case .nominal: 0; case .fair: 1; case .serious: 2; case .critical: 3; @unknown default: 0 }
    }
    fileprivate static func name(_ state: ProcessInfo.ThermalState) -> String {
        switch state { case .nominal: "正常"; case .fair: "偏暖"; case .serious: "高溫"; case .critical: "嚴重"; @unknown default: "未知" }
    }
}

private struct StatusCard<Content: View>: View {
    let title: String
    let symbol: String
    let tint: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .foregroundStyle(tint)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
