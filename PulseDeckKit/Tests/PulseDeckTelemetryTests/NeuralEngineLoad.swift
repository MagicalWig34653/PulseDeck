#if os(macOS)
import CoreML
import Foundation
@testable import PulseDeckTelemetry

/// Core ML load for the Neural Engine, using an audio classification model that ships with macOS
/// (SoundAnalysis), so no model file has to live in the repository.
struct NeuralEngineLoad: Sendable {
    private static let modelURL = URL(fileURLWithPath: "/System/Library/Frameworks/SoundAnalysis.framework/Versions/A/Resources/SNVGGishEmbeddingModel.mlmodelc")

    /// The Mac has a Neural Engine and the system model is present (CI VMs have no Neural Engine).
    static var isPossible: Bool {
        FileManager.default.fileExists(atPath: modelURL.path)
            && MLModel.availableComputeDevices.contains { if case .neuralEngine = $0 { true } else { false } }
            && NeuralEngineMonitor.hasDriver
    }

    func run(for duration: Duration) throws {
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuAndNeuralEngine
        let model = try MLModel(contentsOf: Self.modelURL, configuration: configuration)
        var features: [String: MLMultiArray] = [:]
        for (name, input) in model.modelDescription.inputDescriptionsByName {
            guard let constraint = input.multiArrayConstraint else { continue }
            features[name] = try MLMultiArray(shape: constraint.shape, dataType: constraint.dataType)
        }
        let provider = try MLDictionaryFeatureProvider(dictionary: features)
        let clock = ContinuousClock()
        let end = clock.now + duration
        while clock.now < end {
            _ = try autoreleasepool { try model.prediction(from: provider) }
        }
    }
}
#endif
