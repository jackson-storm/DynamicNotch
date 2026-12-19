//
//  FaceIDIdentityMatcherTests.swift
//  DynamicNotchTests
//

import Foundation
import Testing
@testable import DynamicNotch

struct FaceIDIdentityMatcherTests {
    private func makeGeometry(
        interOcularToMouthRatio: Double = 1.0,
        eyeToNoseRatio: Double = 0.6,
        noseToMouthRatio: Double = 0.4,
        eyeToMouthRatio: Double = 1.0,
        leftEyeWidthRatio: Double = 0.35,
        rightEyeWidthRatio: Double = 0.35,
        noseWidthRatio: Double = 0.32,
        browToEyeRatio: Double = 0.25,
        mouthToChinRatio: Double = 0.65,
        faceAspectRatio: Double = 0.85
    ) -> FaceGeometryDescriptor {
        FaceGeometryDescriptor(
            interOcularToMouthRatio: interOcularToMouthRatio,
            eyeToNoseRatio: eyeToNoseRatio,
            noseToMouthRatio: noseToMouthRatio,
            eyeToMouthRatio: eyeToMouthRatio,
            leftEyeWidthRatio: leftEyeWidthRatio,
            rightEyeWidthRatio: rightEyeWidthRatio,
            noseWidthRatio: noseWidthRatio,
            browToEyeRatio: browToEyeRatio,
            mouthToChinRatio: mouthToChinRatio,
            faceAspectRatio: faceAspectRatio
        )
    }

    private func normalized(_ values: [Float]) -> [Float] {
        let norm = sqrt(values.reduce(0.0) { $0 + Double($1 * $1) })
        return values.map { Float(Double($0) / norm) }
    }

    @Test func matchesEnrolledUserWithHighSimilarityAndCloseGeometry() {
        let geometry = makeGeometry()
        let baseVector = normalized([0.8, 0.4, 0.2, 0.1, 0.5])
        let liveVector = normalized([0.79, 0.41, 0.2, 0.11, 0.49])

        let profile = FaceBiometricProfile(
            version: FaceBiometricProfile.currentVersion,
            createdAt: Date(),
            samples: [
                FaceBiometricSample(featurePrintRevision: 2, featureVector: baseVector, geometry: geometry),
                FaceBiometricSample(featurePrintRevision: 2, featureVector: baseVector, geometry: geometry),
                FaceBiometricSample(featurePrintRevision: 2, featureVector: baseVector, geometry: geometry)
            ]
        )

        let sample = FaceBiometricSample(
            featurePrintRevision: 2,
            featureVector: liveVector,
            geometry: makeGeometry(eyeToNoseRatio: 0.62, eyeToMouthRatio: 1.02)
        )

        let result = FaceIDIdentityMatcher.match(sample: sample, against: profile)
        #expect(result.isMatch == true)
        #expect(result.bestCosineSimilarity >= FaceIDIdentityMatcher.minimumBestCosineSimilarity)
    }

    @Test func rejectsDifferentFaceVector() {
        let geometry = makeGeometry()
        let enrolledVector = normalized([0.9, 0.2, 0.1, 0.05, 0.1])
        let strangerVector = normalized([0.1, 0.8, 0.6, 0.7, 0.2])

        let profile = FaceBiometricProfile(
            version: FaceBiometricProfile.currentVersion,
            createdAt: Date(),
            samples: [
                FaceBiometricSample(featurePrintRevision: 2, featureVector: enrolledVector, geometry: geometry)
            ]
        )

        let strangerSample = FaceBiometricSample(
            featurePrintRevision: 2,
            featureVector: strangerVector,
            geometry: geometry
        )

        let result = FaceIDIdentityMatcher.match(sample: strangerSample, against: profile)
        #expect(result.isMatch == false)
        #expect(result.reason == "Face not recognized")
    }

    @Test func rejectsDifferentFacialGeometryEvenIfFeaturePrintMatches() {
        let vector = normalized([0.8, 0.4, 0.2, 0.1, 0.5])
        let profile = FaceBiometricProfile(
            version: FaceBiometricProfile.currentVersion,
            createdAt: Date(),
            samples: [
                FaceBiometricSample(featurePrintRevision: 2, featureVector: vector, geometry: makeGeometry())
            ]
        )

        let differentGeometry = makeGeometry(
            interOcularToMouthRatio: 1.5,
            eyeToNoseRatio: 0.95,
            eyeToMouthRatio: 1.45,
            noseWidthRatio: 0.65
        )
        let sample = FaceBiometricSample(
            featurePrintRevision: 2,
            featureVector: vector,
            geometry: differentGeometry
        )

        let result = FaceIDIdentityMatcher.match(sample: sample, against: profile)
        #expect(result.isMatch == false)
    }

    @Test func failsClosedWhenFeaturePrintRevisionIsIncompatible() {
        let geometry = makeGeometry()
        let vector = normalized([0.8, 0.4, 0.2, 0.1, 0.5])
        let profile = FaceBiometricProfile(
            version: FaceBiometricProfile.currentVersion,
            createdAt: Date(),
            samples: [
                FaceBiometricSample(featurePrintRevision: 1, featureVector: vector, geometry: geometry)
            ]
        )

        let sample = FaceBiometricSample(
            featurePrintRevision: 2,
            featureVector: vector,
            geometry: geometry
        )

        let result = FaceIDIdentityMatcher.match(sample: sample, against: profile)
        #expect(result.isMatch == false)
        #expect(result.reason?.contains("incompatible") == true)
    }
}
