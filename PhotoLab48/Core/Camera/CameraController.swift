import Foundation
import AVFoundation
import Combine
import UIKit
import Photos
import CoreMedia

final class CameraController: NSObject, ObservableObject {
    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "com.photolab48.camera.session")
    private var videoInput: AVCaptureDeviceInput?
    private var photoOutput: AVCapturePhotoOutput?
    private var currentDevice: AVCaptureDevice?
    private var position: AVCaptureDevice.Position = .back
    private var isConfigured = false
    private var countdownTimer: Timer?

    private var requestedResolution = "48 Мп"
    private var manualISO: Float?
    private var manualShutter: Double?
    private var exposureBias: Float = 0
    private var manualWBKelvin: Float?
    private var focusSetting = "AF"
    private var manualFocusPosition: Float = 0.5

    @Published var isReady = false
    @Published var permissionDenied = false
    @Published var noCamera = false
    @Published var isFrontCamera = false
    @Published var countdown: Int?
    @Published var lastCapturedImage: UIImage?
    @Published var notice: String?

    deinit {
        countdownTimer?.invalidate()
    }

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
        if output.isAppleProRAWSupported {
            output.isAppleProRAWEnabled = true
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
        var bestArea = -1.0
        for format in device.formats {
            let area = format.supportedMaxPhotoDimensions.map { Double($0.width) * Double($0.height) }.max() ?? 0
            if area > bestArea {
                bestArea = area
                bestFormat = format
            }
        }
        if let bestFormat = bestFormat, bestArea > 0 {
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

    func selectLens(_ lens: LensOption) {
        sessionQueue.async { [weak self] in
            guard let self = self, let output = self.photoOutput else { return }

            if self.position == .front && lens != .wide {
                self.notify("На передней камере доступен только объектив 1×")
                return
            }

            guard let device = self.bestDevice(for: lens, position: self.position) else {
                self.notify("Объектив \(lens.rawValue) недоступен")
                return
            }

            if self.position == .back && device.deviceType != self.deviceType(for: lens) {
                self.notify("Объектив \(lens.rawValue) недоступен на этом устройстве")
                return
            }

            if device === self.currentDevice {
                return
            }

            self.prepareDevice(device)
            guard let newInput = try? self.createInput(for: device) else { return }
            let oldInput = self.videoInput

            self.session.beginConfiguration()
            if let oldInput = oldInput {
                self.session.removeInput(oldInput)
            }
            if self.session.canAddInput(newInput) {
                self.session.addInput(newInput)
                self.videoInput = newInput
                self.currentDevice = device
                if let dims = self.chooseDimensions(format: device.activeFormat, requested: self.requestedResolution) {
                    output.maxPhotoDimensions = dims
                }
            } else if let oldInput = oldInput, self.session.canAddInput(oldInput) {
                self.session.addInput(oldInput)
            }
            if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            self.session.commitConfiguration()
            self.applyAllSettingsLocked()
        }
    }

    func toggleCamera() {
        sessionQueue.async { [weak self] in
            guard let self = self, let output = self.photoOutput else { return }

            let newPosition: AVCaptureDevice.Position = (self.position == .back) ? .front : .back
            guard let device = self.bestDevice(for: .wide, position: newPosition) else {
                self.notify("Камера недоступна")
                return
            }

            self.prepareDevice(device)
            guard let newInput = try? self.createInput(for: device) else { return }
            let oldInput = self.videoInput

            self.session.beginConfiguration()
            if let oldInput = oldInput {
                self.session.removeInput(oldInput)
            }
            if self.session.canAddInput(newInput) {
                self.session.addInput(newInput)
                self.videoInput = newInput
                self.currentDevice = device
                self.position = newPosition
                if let dims = self.chooseDimensions(format: device.activeFormat, requested: self.requestedResolution) {
                    output.maxPhotoDimensions = dims
                }
            } else if let oldInput = oldInput, self.session.canAddInput(oldInput) {
                self.session.addInput(oldInput)
            }
            if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            self.session.commitConfiguration()
            self.applyAllSettingsLocked()
            DispatchQueue.main.async {
                self.isFrontCamera = (self.position == .front)
            }
        }
    }

    func setResolution(_ value: String) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.requestedResolution = value
            self.applyResolutionLocked()
        }
    }

    private func applyResolutionLocked() {
        guard let output = photoOutput, let device = currentDevice else { return }
        guard let dims = chooseDimensions(format: device.activeFormat, requested: requestedResolution) else { return }
        output.maxPhotoDimensions = dims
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
            self.applyAllSettingsLocked()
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

        let clampedBias = min(max(exposureBias, device.minExposureTargetBias), device.maxExposureTargetBias)
        device.setExposureTargetBias(clampedBias, completionHandler: nil)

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
        }
    }

    func capture(flash: String, timer: String, format: String, resolution: String) {
        sessionQueue.async { [weak self] in
            self?.requestedResolution = resolution
        }

        if timer == "3 с" || timer == "10 с" {
            startCountdown(seconds: timer == "10 с" ? 10 : 3, flash: flash, format: format)
        } else {
            captureNow(flash: flash, format: format)
        }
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

    private func captureNow(flash: String, format: String) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            guard self.session.isRunning, let photoOutput = self.photoOutput else {
                self.notify("Камера ещё запускается…")
                return
            }

            let settings = self.makePhotoSettings(format: format, photoOutput: photoOutput)

            let flashMode: AVCaptureDevice.FlashMode
            switch flash {
            case "Вкл":
                flashMode = .on
            case "Выкл":
                flashMode = .off
            default:
                flashMode = .auto
            }
            let supportedFlash = photoOutput.supportedFlashModes.map { $0.intValue }
            if let device = self.currentDevice, device.hasFlash, supportedFlash.contains(flashMode.rawValue) {
                settings.flashMode = flashMode
            }

            photoOutput.capturePhoto(with: settings, delegate: self)
            DispatchQueue.main.async {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
        }
    }

    private func makePhotoSettings(format: String, photoOutput: AVCapturePhotoOutput) -> AVCapturePhotoSettings {
        let codecTypes = photoOutput.availablePhotoCodecTypes

        if format == "JPEG", codecTypes.contains(.jpeg) {
            return AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
        }

        if format == "ProRAW" || format == "RAW+HEIC" {
            if photoOutput.isAppleProRAWSupported, let rawType = photoOutput.availableRawPhotoPixelFormatTypes.first?.uint32Value {
                if format == "RAW+HEIC", codecTypes.contains(.hevc) {
                    return AVCapturePhotoSettings(
                        rawPixelFormatType: rawType,
                        processedFormat: [AVVideoCodecKey: AVVideoCodecType.hevc]
                    )
                }
                return AVCapturePhotoSettings(rawPixelFormatType: rawType, processedFormat: nil)
            }
            notify("RAW недоступен — используется HEIC")
        }

        if codecTypes.contains(.hevc) {
            return AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
        }
        return AVCapturePhotoSettings()
    }

    private func notify(_ message: String) {
        DispatchQueue.main.async { self.notice = message }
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
            notify("Ошибка съёмки: \(error.localizedDescription)")
            return
        }
        guard let data = photo.fileDataRepresentation() else {
            notify("Не удалось получить снимок")
            return
        }

        let ext = fileExtension(for: data)
        _ = CaptureStorage.save(data: data, fileExtension: ext)
        let image = UIImage(data: data)
        DispatchQueue.main.async { [weak self] in
            if let image = image {
                self?.lastCapturedImage = image
            }
        }
        saveToPhotoLibrary(data: data)
    }
}
