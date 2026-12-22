//
//  FaceIDEnrollmentNotchView.swift
//  DynamicNotch
//

internal import AppKit
@preconcurrency import AVFoundation
import SwiftUI
@preconcurrency internal import Vision

struct FaceIDEnrollmentNotchView: View {
    let step: FaceIDEnrollmentStep
    let notchViewModel: NotchViewModel
    
    @ObservedObject var settings: FaceIDSettingsStore
    @ObservedObject var cameraService: FaceIDEnrollmentCameraService
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    @Environment(\.locale) private var locale
    
    @State private var scanCompleted = false
    @State private var scanWorkItem: DispatchWorkItem?
    
    var body: some View {
        VStack {
            switch step {
            case .intro:
                introStepView
                    .padding(.top, isNotchlessScreen ? 20 : 25)
                    .padding(.horizontal, isNotchlessScreen ? 15 : 40)
            case .camera:
                cameraStepView
                    .padding(.top, isNotchlessScreen ? 30 : 40)
                    .padding(.horizontal, isNotchlessScreen ? 12 : 45)
            case .success:
                successStepView
                    .padding(.top, isNotchlessScreen ? 0 : 30)
                    .padding(.horizontal, isNotchlessScreen ? 15 : 35)
            }
        }
    }
    
    private var introStepView: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                ScanAnimationView(media: .searching, tintColor: .green)
                    .frame(width: 60, height: 60)
                
                VStack(alignment: .leading, spacing: 5) {
                    Text(locale.dn("notch.faceId.setupTitle", fallback: "Set Up Face ID"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    
                    Text(locale.dn("notch.faceId.setupDesc", fallback: "Position your face in the camera frame and move head to scan.."))
                        .foregroundColor(.gray.opacity(0.6))
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(2)
                }
            }
            
            HStack {
                Button(action: {
                    cameraService.stopEnrollment()
                    notchViewModel.hideTemporaryNotification()
                }) {
                    Text(locale.dn("notch.onboarding.exit", fallback: "Exit"))
                        .fontWeight(.medium)
                        .foregroundStyle(.red)
                }
                .buttonStyle(PrimaryButtonStyle(height: 35, backgroundColor: .red.opacity(0.25)))
                
                Spacer()
                
                Button(action: {
                    scanCompleted = false
                    cameraService.startEnrollment()
                    notchViewModel.send(
                        .showTemporaryNotification(
                            FaceIDEnrollmentNotchContent(
                                step: .camera,
                                settings: settings,
                                notchViewModel: notchViewModel,
                                cameraService: cameraService
                            ),
                            duration: 180.0
                        )
                    )
                }) {
                    Text(locale.dn("notch.onboarding.continue", fallback: "Continue"))
                        .fontWeight(.medium)
                        .foregroundStyle(.blue)
                }
                .buttonStyle(PrimaryButtonStyle(height: 35, backgroundColor: .blue.opacity(0.25)))
            }
        }
    }
    
    private var cameraStepView: some View {
        VStack(spacing: 8) {
            cameraPreview
            Text(cameraService.instructionText)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .accessibilityIdentifier("faceid.enrollment.instruction")
        }
    }

    private var cameraPreview: some View {
        let isScanning = cameraService.isFaceInFrame || scanCompleted
        return ZStack {
            if isScanning {
                FaceIDNotchTickMarksView(
                    progress: cameraService.enrollmentProgress,
                    isCompleted: scanCompleted || cameraService.isCompleted,
                    radius: 95,
                    tickCount: 100,
                    tickLength: 15,
                    tickWidth: 2
                )
            }
            
            ZStack {
                RoundedRectangle(cornerRadius: isScanning ? 100 : 40)
                    .fill(Color.black)
                    .frame(width: isScanning ? 180 : nil, height: isScanning ? 180 : 220)
                
                switch cameraService.cameraState {
                case .running:
                    ZStack {
                        NotchFaceCameraPreviewRepresentable(previewLayer: cameraService.previewLayer)
                            .scaleEffect(x: -1, y: 1)
                        
                        FaceVisionOverlayView(
                            face: cameraService.detectedFace,
                            progress: cameraService.enrollmentProgress,
                            isCompleted: scanCompleted || cameraService.isCompleted,
                            isMirrored: true,
                            sourceAspectRatio: currentCameraAspectRatio()
                        )
                    }
                    .clipShape(RoundedRectangle(cornerRadius: isScanning ? 100 : 40))
                    .frame(width: isScanning ? 180 : nil, height: isScanning ? 180 : 220)
                    
                case .starting:
                    ProgressView()
                        .tint(.white)
                    
                case .permissionDenied:
                    VStack(spacing: 4) {
                        Image(systemName: "camera.fill.badge.ellipsis")
                            .font(.system(size: 22))
                            .foregroundStyle(.orange)
                        Text(locale.dn("notch.faceId.noCamera", fallback: "No Camera Access"))
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    
                case .unavailable(let reason):
                    VStack(spacing: 6) {
                        Image(systemName: "video.slash.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(.secondary)
                        Text(reason)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }
                case .simulated, .uninitialized:
                    EmptyView()
                }
            }
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: isScanning)
        }
        .frame(height: isScanning ? 180 : 220)
        .padding(.bottom, isScanning ? 25 : 0)
        .padding(.top, isNotchlessScreen ? (isScanning ? 5 : 0) : (isScanning ? 10 : 0))
        .onChange(of: cameraService.isCompleted) { _, completed in
            guard completed, !scanCompleted else { return }
            scanCompleted = true
            notchViewModel.send(
                .showTemporaryNotification(
                    FaceIDEnrollmentNotchContent(
                        step: .success,
                        settings: settings,
                        notchViewModel: notchViewModel,
                        cameraService: cameraService
                    ),
                    duration: 3.0
                )
            )
        }
        .onDisappear {
            scanWorkItem?.cancel()
            scanWorkItem = nil
        }
    }
    
    private var successStepView: some View {
        HStack(spacing: 10) {
            ScanAnimationView(media: .success, tintColor: .green)
                .frame(width: 65, height: 65)
            
            VStack(alignment: .leading, spacing: 3) {
                Text(locale.dn("notch.faceId.ready", fallback: "Face ID is Ready"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                
                Text(locale.dn("notch.faceId.readyDesc", fallback: "You can now use Face ID to quickly unlock your Mac"))
                    .foregroundColor(.gray.opacity(0.6))
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(2)
            }
            .padding(.top, isNotchlessScreen ? 5 : 0)
            
            Spacer()
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 8.0) {
                settings.enrollFace()
                settings.isFaceIDEnabled = true
                cameraService.stopEnrollment()
                notchViewModel.hideTemporaryNotification()
            }
        }
    }
    
    private func currentCameraAspectRatio() -> CGFloat {
        guard let input = cameraService.previewLayer.session?.inputs.first as? AVCaptureDeviceInput else {
            return 16.0 / 9.0
        }
        let dims = CMVideoFormatDescriptionGetDimensions(input.device.activeFormat.formatDescription)
        guard dims.height > 0 else { return 16.0 / 9.0 }
        return CGFloat(dims.width) / CGFloat(dims.height)
    }
}

private struct NotchFaceCameraPreviewRepresentable: NSViewRepresentable {
    let previewLayer: AVCaptureVideoPreviewLayer
    
    func makeNSView(context: Context) -> NotchFaceCameraPreviewContainerView {
        NotchFaceCameraPreviewContainerView(previewLayer: previewLayer)
    }
    
    func updateNSView(_ nsView: NotchFaceCameraPreviewContainerView, context: Context) {}
}

private final class NotchFaceCameraPreviewContainerView: NSView {
    private weak var previewLayer: AVCaptureVideoPreviewLayer?
    
    init(previewLayer: AVCaptureVideoPreviewLayer) {
        self.previewLayer = previewLayer
        super.init(frame: .zero)
        self.wantsLayer = true
        self.layer?.masksToBounds = true
        self.layer?.addSublayer(previewLayer)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func layout() {
        super.layout()
        previewLayer?.frame = bounds
    }
}
