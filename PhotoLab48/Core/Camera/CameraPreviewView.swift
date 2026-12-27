import SwiftUI
import AVFoundation
import UIKit
import QuartzCore

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession
    var currentZoom: Double = 1.0
    var onTap: (CGPoint) -> Void
    var onPinch: (Double) -> Void
    var onSwipeLeft: (() -> Void)? = nil
    var onSwipeRight: (() -> Void)? = nil

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.onTap = onTap
        view.onPinch = onPinch
        view.onSwipeLeft = onSwipeLeft
        view.onSwipeRight = onSwipeRight
        view.currentZoom = currentZoom
        view.updateRotation()
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
        uiView.onTap = onTap
        uiView.onPinch = onPinch
        uiView.onSwipeLeft = onSwipeLeft
        uiView.onSwipeRight = onSwipeRight
        uiView.currentZoom = currentZoom
        uiView.updateRotation()
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass {
            AVCaptureVideoPreviewLayer.self
        }

        var previewLayer: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }

        var onTap: ((CGPoint) -> Void)?
        var onPinch: ((Double) -> Void)?
        var onSwipeLeft: (() -> Void)?
        var onSwipeRight: (() -> Void)?
        var currentZoom: Double = 1.0

        private var pinchStartZoom: Double = 1.0
        private var pinchStartScale: CGFloat = 1.0

        private let reticleLayer = CAShapeLayer()

        override init(frame: CGRect) {
            super.init(frame: frame)
            setup()
        }

        required init?(coder: NSCoder) {
            super.init(coder: coder)
            setup()
        }

        private func setup() {
            backgroundColor = .black
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            addGestureRecognizer(tap)

            let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
            pinch.delegate = self
            addGestureRecognizer(pinch)

            let swipeLeft = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipe(_:)))
            swipeLeft.direction = .left
            swipeLeft.delegate = self
            addGestureRecognizer(swipeLeft)

            let swipeRight = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipe(_:)))
            swipeRight.direction = .right
            swipeRight.delegate = self
            addGestureRecognizer(swipeRight)

            reticleLayer.strokeColor = UIColor(red: 1.0, green: 0.839, blue: 0.0, alpha: 1.0).cgColor
            reticleLayer.fillColor = UIColor.clear.cgColor
            reticleLayer.lineWidth = 1.5
            reticleLayer.opacity = 0
            layer.addSublayer(reticleLayer)
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            updateRotation()
        }

        func updateRotation() {
            guard let connection = previewLayer.connection else { return }
            if connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }

        @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
            let point = recognizer.location(in: self)
            let devicePoint = previewLayer.captureDevicePointConverted(fromLayerPoint: point)
            onTap?(devicePoint)

            let size: CGFloat = 64
            let rect = CGRect(x: point.x - size / 2, y: point.y - size / 2, width: size, height: size)
            reticleLayer.path = UIBezierPath(roundedRect: rect, cornerRadius: 6).cgPath
            reticleLayer.removeAllAnimations()
            reticleLayer.opacity = 1

            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1
            fade.toValue = 0
            fade.duration = 0.9
            fade.isRemovedOnCompletion = true
            reticleLayer.add(fade, forKey: "fade")
            reticleLayer.opacity = 0
        }

        @objc private func handleSwipe(_ recognizer: UISwipeGestureRecognizer) {
            if recognizer.direction == .left {
                onSwipeLeft?()
            } else if recognizer.direction == .right {
                onSwipeRight?()
            }
        }

        @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
            switch recognizer.state {
            case .began:
                pinchStartZoom = currentZoom
                pinchStartScale = max(recognizer.scale, 0.01)
            case .changed:
                let scale = recognizer.scale / pinchStartScale
                let desired = pinchStartZoom * scale
                onPinch?(desired)
            default:
                break
            }
        }
    }
}

extension CameraPreviewView.PreviewView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}
