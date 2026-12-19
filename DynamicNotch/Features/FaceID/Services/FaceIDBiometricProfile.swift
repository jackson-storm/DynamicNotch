//
//  FaceIDBiometricProfile.swift
//  DynamicNotch
//

import CoreImage
import CoreVideo
import Foundation
import Security
@preconcurrency internal import Vision

// MARK: - Normalized Facial Geometry Descriptor

/// Scale- and translation-invariant ratios extracted from Vision 2D face landmarks.
/// Provides a lightweight secondary biometric signal alongside feature prints.
nonisolated struct FaceGeometryDescriptor: Codable, Equatable, Sendable {
    /// Distance between eye centers divided by bounding face width (in normalized landmark space).
    let interOcularToMouthRatio: Double
    /// Vertical distance from eye line to nose tip divided by inter-ocular distance.
    let eyeToNoseRatio: Double
    /// Vertical distance from nose tip to mouth center divided by inter-ocular distance.
    let noseToMouthRatio: Double
    /// Vertical distance from eye line to mouth center divided by inter-ocular distance.
    let eyeToMouthRatio: Double
    /// Left eye width divided by inter-ocular distance.
    let leftEyeWidthRatio: Double
    /// Right eye width divided by inter-ocular distance.
    let rightEyeWidthRatio: Double
    /// Nose crest width divided by inter-ocular distance.
    let noseWidthRatio: Double
    /// Average eyebrow-to-eye vertical offset divided by inter-ocular distance.
    let browToEyeRatio: Double
    /// Lower face (mouth to chin/contour bottom) divided by inter-ocular distance.
    let mouthToChinRatio: Double
    /// Jawline/face contour width-to-height ratio.
    let faceAspectRatio: Double

    static func extract(from face: VNFaceObservation) -> FaceGeometryDescriptor? {
        guard let landmarks = face.landmarks,
              let leftEye = landmarks.leftEye,
              let rightEye = landmarks.rightEye,
              let nose = landmarks.nose,
              let outerLips = landmarks.outerLips,
              let leftEyeCenter = centroid(of: leftEye),
              let rightEyeCenter = centroid(of: rightEye),
              let noseCenter = centroid(of: nose),
              let mouthCenter = centroid(of: outerLips)
        else {
            return nil
        }

        let interOcular = distance(leftEyeCenter, rightEyeCenter)
        guard interOcular > 0.05 else { return nil }

        let eyeMid = CGPoint(
            x: (leftEyeCenter.x + rightEyeCenter.x) * 0.5,
            y: (leftEyeCenter.y + rightEyeCenter.y) * 0.5
        )

        let mouthWidth = max(spanX(of: outerLips), 0.001)
        let leftEyeWidth = spanX(of: leftEye)
        let rightEyeWidth = spanX(of: rightEye)
        let noseWidth = spanX(of: nose)

        let eyeToNose = abs(Double(eyeMid.y - noseCenter.y)) / interOcular
        let noseToMouth = abs(Double(noseCenter.y - mouthCenter.y)) / interOcular
        let eyeToMouth = abs(Double(eyeMid.y - mouthCenter.y)) / interOcular

        var browToEye = 0.0
        var browCount = 0.0
        if let leftBrow = landmarks.leftEyebrow, let leftBrowCenter = centroid(of: leftBrow) {
            browToEye += abs(Double(leftBrowCenter.y - leftEyeCenter.y)) / interOcular
            browCount += 1.0
        }
        if let rightBrow = landmarks.rightEyebrow, let rightBrowCenter = centroid(of: rightBrow) {
            browToEye += abs(Double(rightBrowCenter.y - rightEyeCenter.y)) / interOcular
            browCount += 1.0
        }
        let averageBrowToEye = browCount > 0 ? browToEye / browCount : 0.0

        var mouthToChin = 0.0
        var faceAspect = 1.0
        if let contour = landmarks.faceContour, !contour.normalizedPoints.isEmpty {
            let lowestPoint = contour.normalizedPoints.min(by: { $0.y < $1.y }) ?? contour.normalizedPoints[0]
            mouthToChin = abs(Double(mouthCenter.y - lowestPoint.y)) / interOcular
            let contourWidth = spanX(of: contour)
            let contourHeight = max(spanY(of: contour), 0.001)
            faceAspect = contourWidth / contourHeight
        }

        return FaceGeometryDescriptor(
            interOcularToMouthRatio: interOcular / mouthWidth,
            eyeToNoseRatio: eyeToNose,
            noseToMouthRatio: noseToMouth,
            eyeToMouthRatio: eyeToMouth,
            leftEyeWidthRatio: leftEyeWidth / interOcular,
            rightEyeWidthRatio: rightEyeWidth / interOcular,
            noseWidthRatio: noseWidth / interOcular,
            browToEyeRatio: averageBrowToEye,
            mouthToChinRatio: mouthToChin,
            faceAspectRatio: faceAspect
        )
    }

    /// Computes a weighted Euclidean distance between two geometry descriptors.
    /// Smaller values indicate more similar facial proportions.
    func distance(to other: FaceGeometryDescriptor) -> Double {
        let weightedDifferences: [(Double, Double)] = [
            (interOcularToMouthRatio - other.interOcularToMouthRatio, 1.2),
            (eyeToNoseRatio - other.eyeToNoseRatio, 1.5),
            (noseToMouthRatio - other.noseToMouthRatio, 1.3),
            (eyeToMouthRatio - other.eyeToMouthRatio, 1.6),
            (leftEyeWidthRatio - other.leftEyeWidthRatio, 1.0),
            (rightEyeWidthRatio - other.rightEyeWidthRatio, 1.0),
            (noseWidthRatio - other.noseWidthRatio, 1.3),
            (browToEyeRatio - other.browToEyeRatio, 0.9),
            (mouthToChinRatio - other.mouthToChinRatio, 1.1),
            (faceAspectRatio - other.faceAspectRatio, 1.0)
        ]

        let sumSquares = weightedDifferences.reduce(0.0) { acc, pair in
            let scaled = pair.0 * pair.1
            return acc + scaled * scaled
        }
        return sqrt(sumSquares)
    }

    private static func centroid(of region: VNFaceLandmarkRegion2D) -> CGPoint? {
        let points = region.normalizedPoints
        guard !points.isEmpty else { return nil }
        let sum = points.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
        return CGPoint(x: sum.x / CGFloat(points.count), y: sum.y / CGFloat(points.count))
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> Double {
        let dx = Double(a.x - b.x)
        let dy = Double(a.y - b.y)
        return sqrt(dx * dx + dy * dy)
    }

    private static func spanX(of region: VNFaceLandmarkRegion2D) -> Double {
        let points = region.normalizedPoints
        guard let minX = points.map({ Double($0.x) }).min(),
              let maxX = points.map({ Double($0.x) }).max()
        else { return 0.0 }
        return maxX - minX
    }

    private static func spanY(of region: VNFaceLandmarkRegion2D) -> Double {
        let points = region.normalizedPoints
        guard let minY = points.map({ Double($0.y) }).min(),
              let maxY = points.map({ Double($0.y) }).max()
        else { return 0.0 }
        return maxY - minY
    }
}

// MARK: - Stored Biometric Profile

nonisolated struct FaceBiometricSample: Codable, Sendable {
    /// Vision `VNGenerateImageFeaturePrintRequest` revision that generated this vector.
    let featurePrintRevision: Int
    /// L2-normalized float vector extracted from `VNFeaturePrintObservation`.
    let featureVector: [Float]
    /// Normalized geometric proportions extracted from facial landmarks.
    let geometry: FaceGeometryDescriptor
}

nonisolated struct FaceBiometricProfile: Codable, Sendable {
    static let currentVersion = 1

    let version: Int
    let createdAt: Date
    let samples: [FaceBiometricSample]
}

// MARK: - Match Result

nonisolated struct FaceMatchResult: Sendable {
    let isMatch: Bool
    let bestCosineSimilarity: Double
    let averageTopKCosineSimilarity: Double
    let bestGeometryDistance: Double
    let reason: String?
}

// MARK: - Keychain Persistence

nonisolated enum FaceIDProfileStore {
    private static let serviceName = "com.Jackson.DynamicNotch.FaceID.Profile"
    private static let accountName = NSUserName()

    @discardableResult
    static func saveProfile(_ profile: FaceBiometricProfile) -> Bool {
        guard !profile.samples.isEmpty else { return false }

        do {
            let data = try JSONEncoder().encode(profile)
            return FaceIDKeychainService.saveData(data, service: serviceName, account: accountName)
        } catch {
            return false
        }
    }

    static func loadProfile() -> FaceBiometricProfile? {
        guard let data = FaceIDKeychainService.getData(service: serviceName, account: accountName) else {
            return nil
        }

        do {
            let profile = try JSONDecoder().decode(FaceBiometricProfile.self, from: data)
            guard profile.version == FaceBiometricProfile.currentVersion, !profile.samples.isEmpty else {
                return nil
            }
            return profile
        } catch {
            return nil
        }
    }

    static func deleteProfile() {
        FaceIDKeychainService.deleteData(service: serviceName, account: accountName)
    }

    static var hasEnrolledProfile: Bool {
        loadProfile() != nil
    }
}

// MARK: - Feature Print Extraction & Identity Matching

nonisolated enum FaceIDIdentityMatcher {
    /// Minimum cosine similarity against the best enrolled sample.
    static let minimumBestCosineSimilarity: Double = 0.80
    /// Minimum average cosine similarity across the top-K enrolled samples.
    static let minimumTopKCosineSimilarity: Double = 0.74
    /// Maximum allowed weighted Euclidean distance between geometric landmark descriptors.
    static let maximumGeometryDistance: Double = 0.60

    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// Extracts a biometric sample (L2-normalized Vision feature print + geometry descriptor)
    /// from the tightly cropped face region in the provided camera pixel buffer.
    static func extractSample(
        from pixelBuffer: CVPixelBuffer,
        face: VNFaceObservation
    ) -> FaceBiometricSample? {
        guard let geometry = FaceGeometryDescriptor.extract(from: face) else {
            return nil
        }

        guard let croppedFace = cropFaceImage(from: pixelBuffer, boundingBox: face.boundingBox) else {
            return nil
        }

        let request = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: croppedFace, options: [:])

        do {
            try handler.perform([request])
            guard let observation = request.results?.first as? VNFeaturePrintObservation,
                  let normalizedVector = extractNormalizedFloatVector(from: observation)
            else {
                return nil
            }

            return FaceBiometricSample(
                featurePrintRevision: request.revision,
                featureVector: normalizedVector,
                geometry: geometry
            )
        } catch {
            return nil
        }
    }

    /// Evaluates whether a live sample matches the enrolled biometric profile.
    static func match(
        sample: FaceBiometricSample,
        against profile: FaceBiometricProfile
    ) -> FaceMatchResult {
        let compatibleSamples = profile.samples.filter {
            $0.featurePrintRevision == sample.featurePrintRevision &&
            $0.featureVector.count == sample.featureVector.count
        }

        guard !compatibleSamples.isEmpty else {
            return FaceMatchResult(
                isMatch: false,
                bestCosineSimilarity: 0,
                averageTopKCosineSimilarity: 0,
                bestGeometryDistance: .greatestFiniteMagnitude,
                reason: "Face profile incompatible. Please re-enroll."
            )
        }

        let similarities = compatibleSamples
            .map { cosineSimilarity(sample.featureVector, $0.featureVector) }
            .sorted(by: >)

        let bestSimilarity = similarities.first ?? 0
        let topKCount = min(3, similarities.count)
        let averageTopK = similarities.prefix(topKCount).reduce(0.0, +) / Double(topKCount)

        let bestGeometryDistance = compatibleSamples
            .map { sample.geometry.distance(to: $0.geometry) }
            .min() ?? .greatestFiniteMagnitude

        let featurePass = bestSimilarity >= minimumBestCosineSimilarity && averageTopK >= minimumTopKCosineSimilarity
        let geometryPass = bestGeometryDistance <= maximumGeometryDistance
        let isMatch = featurePass && geometryPass

        return FaceMatchResult(
            isMatch: isMatch,
            bestCosineSimilarity: bestSimilarity,
            averageTopKCosineSimilarity: averageTopK,
            bestGeometryDistance: bestGeometryDistance,
            reason: isMatch ? nil : "Face not recognized"
        )
    }

    // MARK: - Private Helpers

    /// Crops tightly around the detected face to focus on facial features rather than background.
    private static func cropFaceImage(
        from pixelBuffer: CVPixelBuffer,
        boundingBox: CGRect
    ) -> CGImage? {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        let imageExtent = ciImage.extent
        let width = imageExtent.width
        let height = imageExtent.height
        guard width > 0, height > 0 else { return nil }

        // Vision boundingBox is normalized with origin at bottom-left, matching CIImage coordinates.
        let rawRect = CGRect(
            x: boundingBox.origin.x * width,
            y: boundingBox.origin.y * height,
            width: boundingBox.width * width,
            height: boundingBox.height * height
        )

        // Small padding captures brows/chin/jawline without pulling in excessive background.
        let padX = rawRect.width * 0.06
        let padY = rawRect.height * 0.08
        let paddedRect = rawRect.insetBy(dx: -padX, dy: -padY).intersection(imageExtent).integral

        guard paddedRect.width >= 32, paddedRect.height >= 32 else {
            return nil
        }

        let cropped = ciImage.cropped(to: paddedRect)
        return ciContext.createCGImage(cropped, from: paddedRect)
    }

    private static func extractNormalizedFloatVector(
        from observation: VNFeaturePrintObservation
    ) -> [Float]? {
        guard observation.elementType == .float else { return nil }

        let count = observation.elementCount
        guard count > 0, observation.data.count >= count * MemoryLayout<Float>.stride else {
            return nil
        }

        var vector = [Float](repeating: 0, count: count)
        _ = vector.withUnsafeMutableBytes { destination in
            observation.data.copyBytes(to: destination, count: count * MemoryLayout<Float>.stride)
        }

        var normSquared: Double = 0
        for value in vector {
            guard value.isFinite else { return nil }
            let d = Double(value)
            normSquared += d * d
        }

        let norm = sqrt(normSquared)
        guard norm > 1e-6 else { return nil }

        let invNorm = Float(1.0 / norm)
        return vector.map { $0 * invNorm }
    }

    static func cosineSimilarity(_ a: [Float], _ b: [Float]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var dot: Double = 0
        for i in 0..<a.count {
            dot += Double(a[i]) * Double(b[i])
        }
        return dot
    }
}
