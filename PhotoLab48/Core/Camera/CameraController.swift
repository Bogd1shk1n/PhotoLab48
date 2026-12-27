import Foundation
import AVFoundation
import Combine
import UIKit
import Photos
import CoreMedia
import CoreImage
import Vision
import ImageIO

struct SequenceShot {
    let flash: String
    let format: String
    let evBias: Float
}

final class CameraController: NSObject, ObservableObject {
    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "com.photolab48.camera.session")
    private var videoInput: AVCaptureDeviceInput?
    private var photoOutput: AVCapturePhotoOutput?
    private var currentDevice: AVCaptureDevice?
    private var position: AVCaptureDevice.Position = .back

    private var requestedResolution = "48 Мп"
    private var manualISO: Float?
    private var manualShutter: Double?
    private var exposureBias: Float = 0
    private var manualWBKelvin: Float?
    private var focusSetting = "AF"
    private var manualFocusPosition: Float = 0.5
    private var storedManual: (iso: Float?, shutter: Double?, ev: Float, wb: Float?, focus: String)?
    private var currentMode: ShootingMode = .auto
    private var livePhotoOn = false
    private var photoStyle: PhotoStyle = .standard

    private var pendingSequence: [SequenceShot] = []
    private var sequenceTotal = 0
    private var sequenceCompleted = 0
    private var countdownTimer: Timer?

    // Фотографические режимы iOS 18 и обработка
    private var activeCameraMode: CameraMode = .photo
    private var aspectRatioSetting = "4:3"
    private var portraitAperture: Double = 2.8

    // Ночной режим (объединение нескольких кадров)
    private var nightEnabled = true
    private var nightActive = false
    private var nightFrames: [Data] = []
    private var nightRemaining = 0
    private var nightFormat = "HEIC"

    // Панорама (последовательный захват кадров и сшивка)
    private var videoDataOutput: AVCaptureVideoDataOutput?
    private let videoDataQueue = DispatchQueue(label: "com.photolab48.camera.videodata")
    private var panoFrames: [CGImage] = []
    private var panoCapturing = false
    private var lastPanoSample: CFAbsoluteTime = 0
    private let panoMaxFrames = 48

    @Published var isReady = false
    @Published var permissionDenied = false
    @Published var noCamera = false
    @Published var isFrontCamera = false
    @Published var countdown: Int?
    @Published var lastCapturedImage: UIImage?
    @Published var notice: String?
    @Published var currentLens: LensOption = .wide
    @Published var currentZoom: Double = 1.0
    @Published var manualValuesVersion = 0
    @Published var cameraMode: CameraMode = .photo
    @Published var isNightMode = false
    @Published var isProcessing = false
    @Published var isPanoramaCapturing = false
    @Published var panoramaFrameCount = 0
    @Published var isAELocked = false
    @Published var isMacroOn = false

    deinit {
        countdownTimer?.invalidate()
    }

    // MARK: Lifecycle

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            DispatchQueue.main.async {
                self.permissionDenied = false
            }
            configureAndRunIfNeeded()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    if granted {
                        self.configureAndRunIfNeeded()
                    } else {
                        self.permissionDenied = true
                    }
                }
            }
        case .denied, .restricted:
            DispatchQueue.main.async { self.permissionDenied = true }
        @unknown default:
            DispatchQueue.main.async { self.permissionDenied = true }
        }
    }

    func resume() {
        sessionQueue.async { [weak self] in
            guard let self = self, self.isConfigured else { return }
            self.startRunningIfNeeded()
        }
    }

    func pause() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    private var isConfigured = false

    private func configureAndRunIfNeeded() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if !self.isConfigured {
                self.configureSession()
            }
            if self.isConfigured {
                self.startRunningIfNeeded()
            }
        }
    }

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .photo

        guard let device = bestDevice(for: .wide, position: .back) else {
            session.commitConfiguration()
            DispatchQueue.main.async { self.noCamera = true }
            return
        }

        prepareDevice(device)

        guard let input = try? createInput(for: device), session.canAddInput(input) else {
            session.commitConfiguration()
            DispatchQueue.main.async { self.noCamera = true }
            return
        }

        session.addInput(input)
        videoInput = input
        currentDevice = device

        let output = AVCapturePhotoOutput()
        guard session.canAddOutput(output) else {
            session.commitConfiguration()
            DispatchQueue.main.async { self.noCamera = true }
            return
        }

        session.addOutput(output)
        photoOutput = output
        output.maxPhotoQualityPrioritization = .quality
        output.isAppleProRAWEnabled = output.isAppleProRAWSupported
        if #available(iOS 17.0, *) {
            output.isAutoDeferredPhotoDeliveryEnabled = true
        }

        let videoData = AVCaptureVideoDataOutput()
        videoData.alwaysDiscardsLateVideoFrames = true
        videoData.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)]
        if session.canAddOutput(videoData) {
            session.addOutput(videoData)
            videoData.setSampleBufferDelegate(self, queue: videoDataQueue)
            if let connection = videoData.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            videoDataOutput = videoData
        }

        if let dims = chooseDimensions(format: device.activeFormat, requested: requestedResolution) {
            output.maxPhotoDimensions = dims
        }

        if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }

        session.commitConfiguration()
        isConfigured = true
        applyAllSettingsLocked()
        DispatchQueue.main.async {
            self.isFrontCamera = false
            self.currentLens = .wide
            self.currentZoom = 1.0
        }
    }

    private func startRunningIfNeeded() {
        if !session.isRunning {
            session.startRunning()
        }
        DispatchQueue.main.async { self.isReady = true }
    }

    private func prepareDevice(_ device: AVCaptureDevice) {
        guard (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }

        var bestFormat: AVCaptureDevice.Format?
        var bestFrameRate: Double = -1
        for format in device.formats {
            let frame = format.videoSupportedFrameRateRanges.map { $0.maxFrameRate }.max() ?? 0
            if frame > bestFrameRate {
                bestFrameRate = frame
                bestFormat = format
            }
        }
        if let bestFormat = bestFormat {
            device.activeFormat = bestFormat
        }
        if device.videoZoomFactor != 1.0 {
            device.videoZoomFactor = 1.0
        }
    }

    private func createInput(for device: AVCaptureDevice) throws -> AVCaptureDeviceInput {
        try AVCaptureDeviceInput(device: device)
    }

    private func deviceType(for lens: LensOption) -> AVCaptureDevice.DeviceType {
        switch lens {
        case .ultraWide:
            return .builtInUltraWideCamera
        case .wide:
            return .builtInWideAngleCamera
        case .telephoto:
            return .builtInTelephotoCamera
        }
    }

    private func bestDevice(for lens: LensOption, position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        if position == .front {
            return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
        }

        let types: [AVCaptureDevice.DeviceType] = [
            .builtInUltraWideCamera,
            .builtInWideAngleCamera,
            .builtInTelephotoCamera
        ]
        let discovery = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: .back)
        let wanted = deviceType(for: lens)
        if let exact = discovery.devices.first(where: { $0.deviceType == wanted }) {
            return exact
        }
        return discovery.devices.first(where: { $0.deviceType == .builtInWideAngleCamera }) ?? discovery.devices.first
    }

    // MARK: Camera switching

    private func switchLensTo(_ lens: LensOption, with desiredZoom: Double? = nil) {
        guard let output = photoOutput else { return }

        guard let device = bestDevice(for: lens, position: position) else {
            notify("Объектив \(lens.rawValue) недоступен")
            return
        }

        if position == .front && lens != .wide {
            notify("На передней камере доступен только объектив 1×")
            return
        }

        guard device.deviceType == deviceType(for: lens) else {
            notify("Объектив \(lens.rawValue) недоступен на этом устройстве")
            return
        }

        prepareDevice(device)
        guard let newInput = try? createInput(for: device) else { return }
        let oldInput = videoInput

        session.beginConfiguration()
        defer { session.commitConfiguration() }

        if let oldInput = oldInput {
            session.removeInput(oldInput)
        }
        if session.canAddInput(newInput) {
            session.addInput(newInput)
            videoInput = newInput
            currentDevice = device
            currentLens = lens
            if let dims = chooseDimensions(format: device.activeFormat, requested: requestedResolution) {
                output.maxPhotoDimensions = dims
            }
        } else if let oldInput = oldInput, session.canAddInput(oldInput) {
            session.addInput(oldInput)
        }

        if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }

        applyAllSettingsLocked()

        if let desiredZoom = desiredZoom {
            applyZoom(to: device, desiredZoom: desiredZoom)
        }
        DispatchQueue.main.async {
            self.currentLens = lens
        }
    }

    func selectLens(_ lens: LensOption) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            guard lens != self.currentLens else {
                self.applyZoom(to: self.currentDevice, desiredZoom: lens.cameraZoom)
                return
            }
            self.switchLensTo(lens, with: lens.cameraZoom)
            DispatchQueue.main.async { self.currentZoom = lens.cameraZoom }
        }
    }

    func setZoom(_ desired: Double) {
        sessionQueue.async { [weak self] in
            guard let self = self, let device = self.currentDevice else { return }
            let clamped = min(max(desired, 0.5), 25.0)
            let target = self.lensForZoom(clamped)

            if target != self.currentLens {
                if target == .wide || target == .ultraWide || target == .telephoto {
                    self.switchLensTo(target, with: clamped)
                }
                self.applyZoom(to: self.currentDevice, desiredZoom: clamped)
            } else {
                self.applyZoom(to: device, desiredZoom: clamped)
            }

            if self.currentLens == .wide && clamped <= 0.85 {
                // still wide; no lens change needed
            }

            DispatchQueue.main.async { self.currentZoom = clamped }
        }
    }

    private func lensForZoom(_ desired: Double) -> LensOption {
        switch currentLens {
        case .ultraWide:
            return desired > 0.78 ? .wide : .ultraWide
        case .wide:
            if desired < 0.70 { return .ultraWide }
            if desired >= 4.6 { return .telephoto }
            return .wide
        case .telephoto:
            if desired < 4.4 { return .wide }
            return .telephoto
        }
    }

    private func applyZoom(to device: AVCaptureDevice?, desiredZoom: Double) {
        guard let device = device else { return }
        let factor: CGFloat
        switch currentLens {
        case .ultraWide:
            factor = 1.0
        case .wide:
            factor = min(max(desiredZoom, device.minAvailableVideoZoomFactor), min(4.6, device.maxAvailableVideoZoomFactor))
        case .telephoto:
            factor = min(max(desiredZoom / 5.0, device.minAvailableVideoZoomFactor), device.maxAvailableVideoZoomFactor)
        }
        guard (try? device.lockForConfiguration()) != nil else { return }
        device.videoZoomFactor = factor
        device.unlockForConfiguration()
    }

    func toggleCamera() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            let newPosition: AVCaptureDevice.Position = (self.position == .back) ? .front : .back
            guard let device = self.bestDevice(for: .wide, position: newPosition) else {
                self.notify("Камера недоступна")
                return
            }

            self.prepareDevice(device)
            guard let newInput = try? self.createInput(for: device) else { return }
            let oldInput = self.videoInput

            self.session.beginConfiguration()
            defer { self.session.commitConfiguration() }

            if let oldInput = oldInput {
                self.session.removeInput(oldInput)
            }
            if self.session.canAddInput(newInput) {
                self.session.addInput(newInput)
                self.videoInput = newInput
                self.currentDevice = device
                self.position = newPosition
                self.currentLens = .wide
                if let dims = self.chooseDimensions(format: device.activeFormat, requested: self.requestedResolution) {
                    self.photoOutput?.maxPhotoDimensions = dims
                }
                if let connection = self.photoOutput?.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
                    connection.videoRotationAngle = 90
                }
            } else if let oldInput = oldInput, self.session.canAddInput(oldInput) {
                self.session.addInput(oldInput)
            }
            self.applyAllSettingsLocked()
            DispatchQueue.main.async {
                self.isFrontCamera = (self.position == .front)
                self.currentLens = .wide
                self.currentZoom = 1.0
            }
        }
    }

    // MARK: Resolution

    func setResolution(_ value: String) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.requestedResolution = value
            self.applyResolutionLocked()
        }
    }

    func setLivePhoto(_ enabled: Bool) {
        sessionQueue.async { [weak self] in
            guard let self = self, let output = self.photoOutput else { return }
            guard output.isLivePhotoCaptureSupported else { return }
            self.livePhotoOn = enabled
            output.isLivePhotoCaptureEnabled = enabled
        }
    }

    func setPhotoStyle(_ style: PhotoStyle) {
        sessionQueue.async { [weak self] in
            self?.photoStyle = style
        }
    }

    // MARK: Режимы iOS 18 (только фото), соотношение сторон

    func setCameraMode(_ mode: CameraMode) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.activeCameraMode = mode
            if let device = self.currentDevice {
                self.prepareDevice(device)
            }
            if self.session.sessionPreset != .photo, self.session.canSetSessionPreset(.photo) {
                self.session.beginConfiguration()
                self.session.sessionPreset = .photo
                self.session.commitConfiguration()
            }
            if let output = self.photoOutput {
                output.isDepthDataDeliveryEnabled = false
            }
            self.applyAllSettingsLocked()
            DispatchQueue.main.async {
                self.cameraMode = mode
                self.manualValuesVersion += 1
            }
        }
    }

    func setAspectRatio(_ value: String) {
        sessionQueue.async { [weak self] in
            self?.aspectRatioSetting = value
        }
    }

    // MARK: Ночной режим

    func setNightModeEnabled(_ enabled: Bool) {
        sessionQueue.async { [weak self] in
            self?.nightEnabled = enabled
        }
    }

    func updateNightDetection() {
        sessionQueue.async { [weak self] in
            guard let self = self, let device = self.currentDevice else { return }
            let isPhotoMode = self.activeCameraMode == .photo
            let dark = isPhotoMode && (device.iso >= 500 || device.exposureDuration.seconds >= 0.05)
            DispatchQueue.main.async {
                if self.isNightMode != dark { self.isNightMode = dark }
            }
        }
    }

    private func beginNightCapture(format: String) {
        nightActive = true
        nightFrames = []
        nightFormat = format
        nightRemaining = 3
        if let device = currentDevice, (try? device.lockForConfiguration()) != nil {
            let currentDuration = device.exposureDuration
            let currentISO = device.iso
            let activeFormat = device.activeFormat
            var targetDuration = CMTimeMultiplyByFloat64(currentDuration, multiplier: 4.0)
            if CMTimeCompare(targetDuration, activeFormat.maxExposureDuration) > 0 {
                targetDuration = activeFormat.maxExposureDuration
            }
            let halfSecond = CMTime(value: 1, timescale: 2)
            if CMTimeCompare(targetDuration, halfSecond) > 0 {
                targetDuration = halfSecond
            }
            let currentSeconds = max(currentDuration.seconds, 0.0001)
            let targetSeconds = max(targetDuration.seconds, 0.0001)
            let targetISO = min(max(currentISO * Float(currentSeconds / targetSeconds), activeFormat.minISO), activeFormat.maxISO)
            if device.isExposureModeSupported(.custom) {
                device.setExposureModeCustom(duration: targetDuration, iso: targetISO, completionHandler: nil)
            }
            device.unlockForConfiguration()
        }
        DispatchQueue.main.async { self.isProcessing = true }
        firePhoto(flash: "Выкл", format: format)
    }

    private func finishNightCapture(frames: [Data]) {
        applyAllSettingsLocked()
        if let merged = averageFrames(frames) {
            let styled = applyPhotoStyle(photoStyle, to: merged)
            let finalData = applyAspectCrop(aspectRatioSetting, to: styled)
            let ext = fileExtension(for: finalData)
            _ = CaptureStorage.save(data: finalData, fileExtension: ext)
            if let image = UIImage(data: finalData) {
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.lastCapturedImage = image
                    self.notice = "Ночной режим: объединено \(frames.count) кадра"
                }
            }
            saveToPhotoLibrary(data: finalData)
        } else {
            notify("Не удалось объединить кадры ночного режима")
        }
        DispatchQueue.main.async { self.isProcessing = false }
    }

    private func averageFrames(_ frames: [Data]) -> Data? {
        let images = frames.compactMap { UIImage(data: $0) }
        guard let first = images.first else { return nil }
        if images.count == 1 { return frames.first }
        let size = first.size
        guard size.width > 0, size.height > 0 else { return frames.first }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let merged = renderer.image { ctx in
            let rect = CGRect(origin: .zero, size: size)
            first.draw(in: rect)
            for (index, image) in images.dropFirst().enumerated() {
                ctx.cgContext.setAlpha(CGFloat(1.0) / CGFloat(index + 2))
                image.draw(in: rect)
                ctx.cgContext.setAlpha(1.0)
            }
        }
        return merged.jpegData(compressionQuality: 0.95)
    }

    // MARK: Портрет, экспозиция, AE/AF Lock, макро, серия

    func setPortraitAperture(_ value: Double) {
        sessionQueue.async { [weak self] in
            self?.portraitAperture = value
        }
    }

    func setExposureBias(_ value: Float) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.exposureBias = value
            self.applyAllSettingsLocked()
            DispatchQueue.main.async { self.manualValuesVersion += 1 }
        }
    }

    func lockFocusAndExposure(at point: CGPoint) {
        sessionQueue.async { [weak self] in
            guard let self = self, let device = self.currentDevice else { return }
            guard (try? device.lockForConfiguration()) != nil else { return }
            defer { device.unlockForConfiguration() }
            if device.isFocusPointOfInterestSupported {
                device.focusPointOfInterest = point
                if device.isFocusModeSupported(.autoFocus) { device.focusMode = .autoFocus }
            }
            if device.isExposurePointOfInterestSupported {
                device.exposurePointOfInterest = point
            }
            if self.manualISO == nil && self.manualShutter == nil && device.isExposureModeSupported(.autoExpose) {
                device.exposureMode = .autoExpose
            }
            DispatchQueue.main.async { self.isAELocked = true }
        }
    }

    func unlockFocusAndExposure() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            DispatchQueue.main.async { self.isAELocked = false }
            self.applyAllSettingsLocked()
        }
    }

    func setMacro(_ enabled: Bool) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            DispatchQueue.main.async {
                self.isMacroOn = enabled
                self.currentZoom = enabled ? 0.5 : 1.0
            }
            guard self.position == .back else { return }
            if enabled {
                self.switchLensTo(.ultraWide, with: 0.5)
            } else {
                self.switchLensTo(.wide, with: 1.0)
            }
        }
    }

    func startBurst(count: Int, flash: String, format: String) {
        let shots = Array(repeating: SequenceShot(flash: flash, format: format, evBias: 0), count: count)
        captureSequence(shots)
    }

    private func applyPortraitBlur(to data: Data) -> Data {
        guard let uiImage = UIImage(data: data), let cgImage = uiImage.cgImage else { return data }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let orientation = cgOrientation(from: uiImage.imageOrientation)
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return data
        }
        guard let observation = request.results?.first, !observation.allInstances.isEmpty else { return data }
        guard let maskBuffer = try? observation.generateScaledMaskForImage(forInstances: observation.allInstances, from: handler) else { return data }
        let source = CIImage(cgImage: cgImage)
        let mask = CIImage(cvPixelBuffer: maskBuffer)
        guard mask.extent.width > 0 else { return data }
        let inverted = mask.applyingFilter("CIColorInvert").cropped(to: source.extent)
        let aperture = CGFloat(portraitAperture)
        let radius = max(3.0, 4.0 + 36.0 / max(aperture, 1.2))
        let blurred = source.clampedToExtent().applyingFilter("CIMaskedVariableBlur", parameters: [
            kCIInputRadiusKey: radius,
            "inputMask": inverted
        ]).cropped(to: source.extent)
        let context = CIContext(options: nil)
        guard let output = context.createCGImage(blurred, from: source.extent) else { return data }
        return UIImage(cgImage: output).jpegData(compressionQuality: 0.95) ?? data
    }

    private func cgOrientation(from orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .upMirrored: return .upMirrored
        case .down: return .down
        case .downMirrored: return .downMirrored
        case .left: return .left
        case .leftMirrored: return .leftMirrored
        case .right: return .right
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }

    // MARK: Панорама

    func togglePanorama() {
        if isPanoramaCapturing {
            stopPanorama()
        } else {
            startPanorama()
        }
    }

    private func startPanorama() {
        sessionQueue.async { [weak self] in
            guard let self = self, self.session.isRunning else { return }
            self.videoDataQueue.async {
                self.panoFrames.removeAll()
                self.lastPanoSample = 0
                self.panoCapturing = true
                DispatchQueue.main.async {
                    self.isPanoramaCapturing = true
                    self.panoramaFrameCount = 0
                }
            }
        }
    }

    private func stopPanorama() {
        videoDataQueue.async { [weak self] in
            self?.finishPanoramaOnVideoQueue()
        }
    }

    private func finishPanoramaOnVideoQueue() {
        if !panoCapturing && panoFrames.isEmpty { return }
        panoCapturing = false
        let frames = panoFrames
        panoFrames.removeAll()
        DispatchQueue.main.async {
            self.isPanoramaCapturing = false
            self.isProcessing = true
        }
        guard !frames.isEmpty else {
            DispatchQueue.main.async { self.isProcessing = false }
            return
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let result = self.stitchPanorama(frames: frames)
            DispatchQueue.main.async {
                self.isProcessing = false
                if let image = result, let data = image.jpegData(compressionQuality: 0.95) {
                    _ = CaptureStorage.save(data: data, fileExtension: "jpg")
                    self.lastCapturedImage = image
                    self.notice = "Панорама: \(frames.count) кадров"
                    self.saveToPhotoLibrary(data: data)
                } else {
                    self.notice = "Панорама не удалась"
                }
            }
        }
    }

    private func capturePanoramaFrame(_ sampleBuffer: CMSampleBuffer) {
        let now = CFAbsoluteTimeGetCurrent()
        if now - lastPanoSample < 0.18 { return }
        lastPanoSample = now
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let ci = CIImage(cvPixelBuffer: pixelBuffer)
        let height = ci.extent.height
        guard height > 0 else { return }
        let scale = 480.0 / height
        let scaled = ci.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let context = CIContext(options: nil)
        guard let cg = context.createCGImage(scaled, from: scaled.extent) else { return }
        panoFrames.append(cg)
        let count = panoFrames.count
        DispatchQueue.main.async { self.panoramaFrameCount = count }
        if count >= panoMaxFrames {
            finishPanoramaOnVideoQueue()
        }
    }

    private func grayscaleBytes(_ image: CGImage, width w: Int, height h: Int) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: w * h)
        let space = CGColorSpaceCreateDeviceGray()
        bytes.withUnsafeMutableBytes { buffer in
            if let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: space, bitmapInfo: CGImageAlphaInfo.none.rawValue) {
                context.interpolationQuality = .low
                context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            }
        }
        return bytes
    }

    private func bestShift(prev: [UInt8], cur: [UInt8], w: Int, h: Int) -> Int? {
        let minOverlap = max(24, w / 5)
        let maxShift = w - minOverlap
        guard maxShift > 4 else { return nil }
        var bestShiftValue = -1
        var bestScore = Double.greatestFiniteMagnitude
        var shift = 4
        while shift <= maxShift {
            var diff = 0
            var count = 0
            var x = shift
            while x < w {
                let cx = x - shift
                var y = 0
                while y < h {
                    diff += abs(Int(prev[y * w + x]) - Int(cur[y * w + cx]))
                    count += 1
                    y += 6
                }
                x += 3
            }
            if count > 0 {
                let score = Double(diff) / Double(count)
                if score < bestScore {
                    bestScore = score
                    bestShiftValue = shift
                }
            }
            shift += 2
        }
        guard bestShiftValue > 0, bestScore < 45 else { return nil }
        return bestShiftValue
    }

    private func stitchPanorama(frames: [CGImage]) -> UIImage? {
        guard let first = frames.first else { return nil }
        let fw = first.width
        let fh = first.height
        guard fw > 0, fh > 0 else { return nil }

        let sampleW = 240
        let sampleH = max(1, Int(Double(fh) * Double(sampleW) / Double(fw)))
        var prevGray = grayscaleBytes(first, width: sampleW, height: sampleH)
        var placed: [(CGImage, Int)] = [(first, 0)]
        var totalWidth = fw
        let maxPanoramaWidth = 7000

        for frame in frames.dropFirst() {
            let curGray = grayscaleBytes(frame, width: sampleW, height: sampleH)
            guard let shift = bestShift(prev: prevGray, cur: curGray, w: sampleW, h: sampleH) else {
                prevGray = curGray
                continue
            }
            let fullShift = Int(Double(shift) * Double(fw) / Double(sampleW))
            guard fullShift > 0 else { continue }
            if totalWidth + fullShift > maxPanoramaWidth { break }
            let nextX = (placed.last?.1 ?? 0) + fullShift
            placed.append((frame, nextX))
            totalWidth += fullShift
            prevGray = curGray
        }
        if placed.count < 2 { return UIImage(cgImage: first) }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: totalWidth, height: fh), format: format)
        return renderer.image { _ in
            for (frame, x) in placed {
                UIImage(cgImage: frame).draw(in: CGRect(x: x, y: 0, width: fw, height: fh))
            }
        }
    }

    private func applyResolutionLocked() {
        guard let output = photoOutput, let device = currentDevice else { return }
        guard let dims = chooseDimensions(format: device.activeFormat, requested: requestedResolution) else { return }
        output.maxPhotoDimensions = dims
    }

    private func currentPhotoDimensions() -> CMVideoDimensions? {
        guard let device = currentDevice else { return nil }
        return chooseDimensions(format: device.activeFormat, requested: requestedResolution)
    }

    private func chooseDimensions(format: AVCaptureDevice.Format, requested: String) -> CMVideoDimensions? {
        let dims = format.supportedMaxPhotoDimensions
        guard !dims.isEmpty else { return nil }

        func area(_ d: CMVideoDimensions) -> Double {
            Double(d.width) * Double(d.height)
        }

        let largest = dims.max { area($0) < area($1) }

        switch requested {
        case "48 Мп":
            return dims.min { abs(area($0) - 48_000_000) < abs(area($1) - 48_000_000) }
        case "24 Мп":
            return dims.min { abs(area($0) - 24_000_000) < abs(area($1) - 24_000_000) }
        case "12 Мп":
            return dims.min { abs(area($0) - 12_000_000) < abs(area($1) - 12_000_000) }
        case "Авто":
            if let twelve = dims.min(by: { abs(area($0) - 12_000_000) < abs(area($1) - 12_000_000) }),
               abs(area(twelve) - 12_000_000) < 6_000_000 {
                return twelve
            }
            return largest
        default:
            return largest
        }
    }

    // MARK: Manual settings

    func apply(parameter: ProParameter, option: String) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            switch parameter {
            case .iso:
                self.manualISO = (option == "Auto") ? nil : Float(option)
            case .shutter:
                self.manualShutter = self.parseShutter(option)
            case .ev:
                self.exposureBias = Float(option) ?? 0
            case .wb:
                if option == "Auto" || option == "Custom" {
                    self.manualWBKelvin = nil
                } else {
                    self.manualWBKelvin = Float(option.replacingOccurrences(of: "K", with: ""))
                }
            case .focus:
                self.focusSetting = option
            }
            self.storedManual = (self.manualISO, self.manualShutter, self.exposureBias, self.manualWBKelvin, self.focusSetting)
            self.applyAllSettingsLocked()
            DispatchQueue.main.async { self.manualValuesVersion += 1 }
        }
    }

    func latestManualValues() -> [String: String] {
        var vals: [String: String] = [:]
        vals[ProParameter.iso.rawValue] = manualISO.map { "\(Int($0))" } ?? "Auto"
        vals[ProParameter.shutter.rawValue] = manualShutter.map { formatShutter($0) } ?? "Auto"
        vals[ProParameter.ev.rawValue] = String(format: "%.1f", exposureBias)
        vals[ProParameter.wb.rawValue] = manualWBKelvin.map { "\(Int($0))K" } ?? "Auto"
        vals[ProParameter.focus.rawValue] = focusSetting
        return vals
    }

    func saveAndGetManualValues() -> [String: String] {
        latestManualValues()
    }

    func currentExposureBias() -> Float {
        exposureBias
    }

    // MARK: Modes

    func applyMode(_ mode: ShootingMode) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            switch mode {
            case .manual:
                if let stored = self.storedManual {
                    self.manualISO = stored.iso
                    self.manualShutter = stored.shutter
                    self.exposureBias = stored.ev
                    self.manualWBKelvin = stored.wb
                    self.focusSetting = stored.focus
                } else {
                    self.resetManual()
                }
                self.applyAllSettingsLocked()
            case .night:
                self.manualISO = 100
                self.manualShutter = 0.5
                self.exposureBias = 0
                self.manualWBKelvin = nil
                self.focusSetting = "AF"
                self.applyAllSettingsLocked()
            case .longExposure:
                if let stored = self.storedManual {
                    self.manualISO = stored.iso
                    self.manualShutter = stored.shutter
                    self.exposureBias = stored.ev
                    self.manualWBKelvin = stored.wb
                    self.focusSetting = stored.focus
                }
                if self.manualShutter == nil { self.manualShutter = 0.5 }
                if self.manualISO == nil { self.manualISO = 100 }
                self.applyAllSettingsLocked()
            default:
                self.resetManual()
                self.applyAllSettingsLocked()
            }

            self.currentMode = mode

            if mode == .macro {
                if self.position == .back && self.currentLens != .ultraWide {
                    self.switchLensTo(.ultraWide, with: 0.5)
                } else if self.position == .back {
                    self.applyZoom(to: self.currentDevice, desiredZoom: 0.5)
                }
            } else if mode == .portrait {
                if let output = self.photoOutput {
                    output.isDepthDataDeliveryEnabled = true
                }
            } else if let output = self.photoOutput {
                output.isDepthDataDeliveryEnabled = false
            }

            DispatchQueue.main.async {
                self.manualValuesVersion += 1
                self.currentZoom = self.currentLens == .ultraWide ? 0.5 : (self.currentLens == .telephoto ? 5.0 : 1.0)
                self.isReady = true
            }
        }
    }

    private func resetManual() {
        manualISO = nil
        manualShutter = nil
        exposureBias = 0
        manualWBKelvin = nil
        focusSetting = "AF"
    }

    func currentManualIsStored() -> Bool {
        storedManual != nil
    }

    // MARK: Shutter / modes

    func capture(flash: String, timer: String, format: String, resolution: String) {
        sessionQueue.async { [weak self] in
            self?.requestedResolution = resolution
        }

        if timer == "3 с" || timer == "10 с" || timer == "5 с" {
            let seconds: Int
            switch timer {
            case "5 с": seconds = 5
            case "10 с": seconds = 10
            default: seconds = 3
            }
            startCountdown(seconds: seconds, flash: flash, format: format)
        } else {
            captureNow(flash: flash, format: format)
        }
    }

    func captureSequence(_ shots: [SequenceShot]) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.pendingSequence = shots
            self.sequenceTotal = shots.count
            self.sequenceCompleted = 0
            self.launchNextShot()
        }
    }

    private func launchNextShot() {
        guard !pendingSequence.isEmpty else {
            finishSequenceIfNeeded()
            return
        }
        let shot = pendingSequence.removeFirst()
        applyExposureBias(shot.evBias)
        captureNow(flash: shot.flash, format: shot.format)
    }

    private func resetBias() {
        guard let device = currentDevice else { return }
        guard (try? device.lockForConfiguration()) != nil else { return }
        device.setExposureTargetBias(0, completionHandler: nil)
        device.unlockForConfiguration()
    }

    private func applyExposureBias(_ bias: Float) {
        guard let device = currentDevice else { return }
        guard (try? device.lockForConfiguration()) != nil else { return }
        let clamped = min(max(bias, device.minExposureTargetBias), device.maxExposureTargetBias)
        device.setExposureTargetBias(clamped, completionHandler: nil)
        device.unlockForConfiguration()
    }

    private func captureNow(flash: String, format: String) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            guard self.session.isRunning, self.photoOutput != nil else {
                self.notify("Камера ещё запускается…")
                if self.sequenceTotal > 1 {
                    self.sequenceCompleted += 1
                    self.finishSequenceIfNeeded()
                }
                return
            }

            if self.activeCameraMode == .photo, self.nightEnabled, self.isNightMode, !self.nightActive,
               self.manualISO == nil, self.manualShutter == nil, self.sequenceTotal <= 1 {
                self.beginNightCapture(format: format)
                return
            }
            self.firePhoto(flash: flash, format: format)
        }
    }

    private func firePhoto(flash: String, format: String) {
        guard let photoOutput = self.photoOutput else { return }
        let dims = currentPhotoDimensions()
        let settings = makePhotoSettings(format: format, photoOutput: photoOutput, dims: dims)

        let flashMode: AVCaptureDevice.FlashMode
        switch flash {
        case "Вкл":
            flashMode = .on
        case "Выкл":
            flashMode = .off
        default:
            flashMode = .auto
        }
        if let device = currentDevice, device.hasFlash, photoOutput.supportedFlashModes.contains(flashMode) {
            settings.flashMode = flashMode
        }

        photoOutput.capturePhoto(with: settings, delegate: self)
        DispatchQueue.main.async {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
    }

    private func makePhotoSettings(format: String, photoOutput: AVCapturePhotoOutput, dims: CMVideoDimensions?) -> AVCapturePhotoSettings {
        let settings = basePhotoSettings(format: format, photoOutput: photoOutput, dims: dims)
        if livePhotoOn, photoOutput.isLivePhotoCaptureEnabled {
            let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("live-\(UUID().uuidString).mov")
            settings.livePhotoMovieFileURL = url
        }
        return settings
    }

    private func basePhotoSettings(format: String, photoOutput: AVCapturePhotoOutput, dims: CMVideoDimensions?) -> AVCapturePhotoSettings {
        let codecTypes = photoOutput.availablePhotoCodecTypes

        if format == "JPEG", codecTypes.contains(.jpeg) {
            let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            if let dims = dims { settings.maxPhotoDimensions = dims }
            return settings
        }

        if format == "ProRAW" || format == "RAW+HEIC" {
            if photoOutput.isAppleProRAWSupported, let rawType = photoOutput.availableRawPhotoPixelFormatTypes.first {
                let settings: AVCapturePhotoSettings
                if format == "RAW+HEIC", codecTypes.contains(.hevc) {
                    settings = AVCapturePhotoSettings(rawPixelFormatType: rawType, processedFormat: [AVVideoCodecKey: AVVideoCodecType.hevc])
                } else {
                    settings = AVCapturePhotoSettings(rawPixelFormatType: rawType, processedFormat: nil)
                }
                if let dims = dims { settings.maxPhotoDimensions = dims }
                return settings
            }
            notify("RAW недоступен — используется HEIC")
        }

        let settings = codecTypes.contains(.hevc) ? AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc]) : AVCapturePhotoSettings()
        if let dims = dims { settings.maxPhotoDimensions = dims }
        return settings
    }

    private func startCountdown(seconds: Int, flash: String, format: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.countdownTimer?.invalidate()
            self.countdown = seconds
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            self.countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
                guard let self = self, let current = self.countdown else {
                    timer.invalidate()
                    return
                }
                if current > 1 {
                    self.countdown = current - 1
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } else {
                    timer.invalidate()
                    self.countdownTimer = nil
                    self.countdown = nil
                    self.captureNow(flash: flash, format: format)
                }
            }
        }
    }

    private func parseShutter(_ option: String) -> Double? {
        if option == "Auto" {
            return nil
        }
        if option.hasSuffix("″") {
            return Double(option.dropLast())
        }
        if option.contains("/") {
            let parts = option.split(separator: "/")
            if parts.count == 2, let numerator = Double(parts[0]), let denominator = Double(parts[1]) {
                return numerator / denominator
            }
        }
        return Double(option)
    }

    private func formatShutter(_ duration: Double) -> String {
        if duration >= 1 {
            let intPart = Int(duration)
            if Double(intPart) == duration { return "\(intPart)″" }
            return String(format: "%.1f″", duration)
        }
        let denominator = Int((1.0 / duration).rounded())
        return "1/\(max(denominator, 1))"
    }

    private func applyAllSettingsLocked() {
        guard let device = currentDevice else { return }
        guard (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }

        let duration = manualShutter.map { CMTimeMakeWithSeconds($0, preferredTimescale: 1_000_000_000) }
        if manualISO != nil || duration != nil {
            if device.isExposureModeSupported(.custom) {
                let format = device.activeFormat
                let targetISO = min(max(manualISO ?? device.iso, format.minISO), format.maxISO)
                var targetDuration = duration ?? device.exposureDuration
                targetDuration = clampTime(targetDuration, minimum: format.minExposureDuration, maximum: format.maxExposureDuration)
                device.setExposureModeCustom(duration: targetDuration, iso: targetISO, completionHandler: nil)
            }
        } else if device.isExposureModeSupported(.continuousAutoExposure) {
            device.exposureMode = .continuousAutoExposure
        }

        let bias = min(max(exposureBias, device.minExposureTargetBias), device.maxExposureTargetBias)
        device.setExposureTargetBias(bias, completionHandler: nil)

        if let kelvin = manualWBKelvin, device.isWhiteBalanceModeSupported(.locked) {
            let tempTint = AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(temperature: kelvin, tint: 0)
            var gains = device.deviceWhiteBalanceGains(for: tempTint)
            let maxGain = device.maxWhiteBalanceGain
            gains.redGain = min(max(gains.redGain, 1.0), maxGain)
            gains.greenGain = min(max(gains.greenGain, 1.0), maxGain)
            gains.blueGain = min(max(gains.blueGain, 1.0), maxGain)
            device.setWhiteBalanceModeLocked(with: gains, completionHandler: nil)
        } else if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
            device.whiteBalanceMode = .continuousAutoWhiteBalance
        }

        if focusSetting == "MF" {
            if device.isFocusModeSupported(.locked) {
                device.setFocusModeLocked(lensPosition: manualFocusPosition, completionHandler: nil)
            }
        } else if device.isFocusModeSupported(.continuousAutoFocus) {
            device.focusMode = .continuousAutoFocus
        }
    }

    private func clampTime(_ value: CMTime, minimum: CMTime, maximum: CMTime) -> CMTime {
        if CMTimeCompare(value, minimum) < 0 { return minimum }
        if CMTimeCompare(value, maximum) > 0 { return maximum }
        return value
    }

    func focus(at point: CGPoint) {
        sessionQueue.async { [weak self] in
            guard let self = self, let device = self.currentDevice else { return }
            guard (try? device.lockForConfiguration()) != nil else { return }
            defer { device.unlockForConfiguration() }

            if device.isFocusPointOfInterestSupported {
                device.focusPointOfInterest = point
                if self.focusSetting == "MF" {
                    if device.isFocusModeSupported(.locked) {
                        device.focusMode = .locked
                    }
                } else if device.isFocusModeSupported(.continuousAutoFocus) {
                    device.focusMode = .continuousAutoFocus
                }
            }

            if device.isExposurePointOfInterestSupported {
                device.exposurePointOfInterest = point
                if self.manualISO == nil && self.manualShutter == nil && device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                }
            }
            DispatchQueue.main.async { self.isAELocked = false }
        }
    }

    private func notify(_ message: String) {
        DispatchQueue.main.async { self.notice = message }
    }

    private func applyPhotoStyle(_ style: PhotoStyle, to data: Data) -> Data {
        guard style != .standard else { return data }
        guard let input = CIImage(data: data) else { return data }
        var output = input

        switch style {
        case .standard:
            break
        case .vivid:
            if let f = CIFilter(name: "CIColorControls") {
                f.setValue(input, forKey: kCIInputImageKey)
                f.setValue(1.18, forKey: kCIInputSaturationKey)
                f.setValue(1.05, forKey: kCIInputContrastKey)
                if let img = f.outputImage { output = img }
            }
        case .warm:
            if let f = CIFilter(name: "CITemperatureAndTint") {
                f.setValue(input, forKey: kCIInputImageKey)
                f.setValue(CIVector(x: 6800, y: 0), forKey: "inputNeutral")
                f.setValue(CIVector(x: 5600, y: 0), forKey: "inputTargetNeutral")
                if let img = f.outputImage { output = img }
            }
        case .cool:
            if let f = CIFilter(name: "CITemperatureAndTint") {
                f.setValue(input, forKey: kCIInputImageKey)
                f.setValue(CIVector(x: 6800, y: 0), forKey: "inputNeutral")
                f.setValue(CIVector(x: 8200, y: 0), forKey: "inputTargetNeutral")
                if let img = f.outputImage { output = img }
            }
        case .dramatic:
            if let f = CIFilter(name: "CIColorControls") {
                f.setValue(input, forKey: kCIInputImageKey)
                f.setValue(1.15, forKey: kCIInputContrastKey)
                f.setValue(0.92, forKey: kCIInputSaturationKey)
                if let img = f.outputImage { output = img }
            }
        case .mono:
            if let f = CIFilter(name: "CIPhotoEffectNoir") {
                f.setValue(input, forKey: kCIInputImageKey)
                if let img = f.outputImage { output = img }
            }
        }

        let context = CIContext(options: nil)
        guard let cg = context.createCGImage(output, from: output.extent) else { return data }
        return UIImage(cgImage: cg).jpegData(compressionQuality: 0.96) ?? data
    }

    /// Кроп по центру под соотношение сторон 1:1 или 16:9 (4:3 — нативный кадр, без изменений).
    private func applyAspectCrop(_ ratio: String, to data: Data) -> Data {
        guard ratio == "1:1" || ratio == "16:9" else { return data }
        guard let input = CIImage(data: data) else { return data }
        let extent = input.extent
        guard extent.width > 0, extent.height > 0 else { return data }
        let current = extent.width / extent.height
        let target: CGFloat = ratio == "1:1" ? 1.0 : 16.0 / 9.0
        var rect = extent
        if target < current {
            let width = extent.height * target
            rect = CGRect(x: extent.midX - width / 2, y: extent.minY, width: width, height: extent.height)
        } else if target > current {
            let height = extent.width / target
            rect = CGRect(x: extent.minX, y: extent.midY - height / 2, width: extent.width, height: height)
        }
        let cropped = input.cropped(to: rect)
        let context = CIContext(options: nil)
        guard let cgImage = context.createCGImage(cropped, from: rect) else { return data }
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.98) ?? data
    }

    private func fileExtension(for data: Data) -> String {
        let bytes = [UInt8](data.prefix(12))
        if bytes.count >= 2, bytes[0] == 0xFF, bytes[1] == 0xD8 {
            return "jpg"
        }
        if bytes.count >= 12 {
            let tag = String(bytes: bytes[4..<12], encoding: .ascii) ?? ""
            if tag.hasPrefix("ftypheic") || tag.hasPrefix("ftypheix") || tag.hasPrefix("ftypmif1") || tag.hasPrefix("ftyphevc") || tag.hasPrefix("ftypheif") {
                return "heic"
            }
        }
        if bytes.count >= 4, (bytes[0] == 0x49 && bytes[1] == 0x49) || (bytes[0] == 0x4D && bytes[1] == 0x4D) {
            return "dng"
        }
        return "jpg"
    }

    private func saveToPhotoLibrary(data: Data) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else { return }
            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: data, options: nil)
            }, completionHandler: nil)
        }
    }

}

extension CameraController: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error = error {
            if nightActive {
                nightActive = false
                nightFrames = []
                nightRemaining = 0
                sessionQueue.async { [weak self] in
                    guard let self = self else { return }
                    self.applyAllSettingsLocked()
                    DispatchQueue.main.async { self.isProcessing = false }
                }
            }
            notify("Ошибка съёмки: \(error.localizedDescription)")
            sequenceCompleted += 1
            finishSequenceIfNeeded()
            return
        }

        guard let data = photo.fileDataRepresentation() else {
            notify("Не удалось получить снимок")
            sequenceCompleted += 1
            finishSequenceIfNeeded()
            return
        }

        if nightActive {
            nightFrames.append(data)
            nightRemaining -= 1
            if nightRemaining > 0 {
                sessionQueue.async { [weak self] in
                    guard let self = self else { return }
                    self.firePhoto(flash: "Выкл", format: self.nightFormat)
                }
            } else {
                let frames = nightFrames
                nightActive = false
                nightFrames = []
                sessionQueue.async { [weak self] in
                    self?.finishNightCapture(frames: frames)
                }
            }
            return
        }

        let styledData = applyPhotoStyle(photoStyle, to: data)
        let portraitData = (activeCameraMode == .portrait) ? applyPortraitBlur(to: styledData) : styledData
        let finalData = applyAspectCrop(aspectRatioSetting, to: portraitData)
        let ext = fileExtension(for: finalData)
        _ = CaptureStorage.save(data: finalData, fileExtension: ext)
        let image = UIImage(data: finalData)
        DispatchQueue.main.async { [weak self] in
            if let image = image {
                self?.lastCapturedImage = image
                let size = image.size
                if size.width > 0, size.height > 0 {
                    let megapixels = Int((size.width * size.height) / 1_000_000)
                    self?.notice = "Снят: \(Int(size.width)) × \(Int(size.height)) · \(megapixels) Мп"
                }
            }
        }
        saveToPhotoLibrary(data: finalData)

        sequenceCompleted += 1
        finishSequenceIfNeeded()
    }

    private func finishSequenceIfNeeded() {
        if !pendingSequence.isEmpty {
            launchNextShot()
            return
        }
        if sequenceTotal > 1 {
            let count = sequenceCompleted
            DispatchQueue.main.async {
                self.notice = "Снято \(count) из \(self.sequenceTotal)"
            }
            pendingSequence = []
            sequenceTotal = 0
            sequenceCompleted = 0
            resetBias()
            applyAllSettingsLockedAndResetBias()
        }
    }

    private func applyAllSettingsLockedAndResetBias() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.applyAllSettingsLocked()
        }
    }
}

extension CameraController: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard panoCapturing else { return }
        capturePanoramaFrame(sampleBuffer)
    }
}
