import Capacitor
import Foundation
import UIKit

/**
 * Bridges Capacitor to the native FacePlugin liveness implementation.
 *
 * The engine and both camera screens are the native ones — `FaceEngine` from the vendored
 * `FaceLivenessKit`, `ActiveLivenessViewController` and `LivenessCameraViewController`. Nothing
 * about liveness is re-implemented in the web layer, so the camera preview, the anti-spoofing
 * gate, the challenge sequence and the result card behave exactly as they do in
 * Face-LivenessDetection-iOS.
 */
@objc(FaceLivenessSdkPlugin)
public class FaceLivenessSdkPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "FaceLivenessSdkPlugin"
    public let jsName = "FaceLivenessSdk"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "start", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "licenseStatus", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "lastLicenseError", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "machineCode", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "startActiveLiveness", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "startPassiveLiveness", returnType: CAPPluginReturnPromise),
    ]

    // MARK: - Engine

    @objc func start(_ call: CAPPluginCall) {
        let license = call.getString("license") ?? ""
        guard !license.trimmingCharacters(in: .whitespaces).isEmpty else {
            call.reject("A license key is required.", "E_LICENSE")
            return
        }
        // The kit activates and initialises on its own worker and calls back on the main queue.
        FaceEngine.shared.start(license: license) { code in
            call.resolve(["code": code])
        }
    }

    @objc func licenseStatus(_ call: CAPPluginCall) {
        FaceEngine.shared.async {
            let status = FaceEngine.shared.licenseStatus()
            DispatchQueue.main.async { call.resolve(Self.map(status)) }
        }
    }

    @objc func lastLicenseError(_ call: CAPPluginCall) {
        call.resolve(["message": FaceEngine.shared.lastLicenseError()])
    }

    @objc func machineCode(_ call: CAPPluginCall) {
        FaceEngine.shared.async {
            let code = FaceEngine.shared.machineCode()
            DispatchQueue.main.async { call.resolve(["code": code]) }
        }
    }

    // MARK: - Screens

    @objc func startActiveLiveness(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            guard let host = self.bridge?.viewController else {
                call.reject("No view controller to present from.", "E_NO_VIEW_CONTROLLER")
                return
            }
            AppSettings.useFrontCamera = call.getBool("useFrontCamera") ?? true
            AppSettings.livenessThreshold = Float(
                call.getDouble("livenessThreshold")
                    ?? Double(ActiveLivenessOptions.defaultLivenessThreshold))

            ActiveLivenessViewController.present(
                from: host,
                options: Self.options(from: call)
            ) { outcome in
                // A closed screen produces no result, which the web layer reads as null.
                var payload: [String: Any] = [:]
                if let outcome { payload["result"] = Self.map(outcome) }
                call.resolve(payload)
            }
        }
    }

    @objc func startPassiveLiveness(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            guard let host = self.bridge?.viewController else {
                call.reject("No view controller to present from.", "E_NO_VIEW_CONTROLLER")
                return
            }
            AppSettings.useFrontCamera = call.getBool("useFrontCamera") ?? true
            AppSettings.livenessThreshold = Float(call.getDouble("livenessThreshold") ?? 0.5)

            let controller = LivenessCameraViewController()
            let nav = UINavigationController(rootViewController: controller)
            nav.modalPresentationStyle = .fullScreen
            nav.setNavigationBarHidden(true, animated: false)
            host.present(nav, animated: true)
            call.resolve()
        }
    }

    // MARK: - Mapping

    /// Builds the native options from the web payload, falling back to engine defaults.
    private static func options(from call: CAPPluginCall) -> ActiveLivenessOptions {
        var options = ActiveLivenessOptions()
        if let keys = call.getArray("pool", String.self) {
            // Keep the canonical enum order so the pool is stable when randomize is off.
            let wanted = Set(keys)
            let pool = ActiveCheck.allCases.filter { wanted.contains($0.key) }
            if !pool.isEmpty { options.pool = pool }
        }
        func float(_ key: String, _ fallback: Float) -> Float {
            call.getDouble(key).map(Float.init) ?? fallback
        }
        func int(_ key: String, _ fallback: Int) -> Int { call.getInt(key) ?? fallback }
        func bool(_ key: String, _ fallback: Bool) -> Bool { call.getBool(key) ?? fallback }

        options.count = int("count", options.count)
        options.randomize = bool("randomize", options.randomize)
        options.livenessThreshold = float("livenessThreshold", options.livenessThreshold)
        options.passiveSamples = int("passiveSamples", options.passiveSamples)
        options.framesWait = int("framesWait", options.framesWait)
        options.yawThreshold = float("yawThreshold", options.yawThreshold)
        options.pitchThreshold = float("pitchThreshold", options.pitchThreshold)
        options.smileThreshold = float("smileThreshold", options.smileThreshold)
        options.blinkThreshold = float("blinkThreshold", options.blinkThreshold)
        options.blinksNumber = int("blinksNumber", options.blinksNumber)
        options.perspectiveThreshold = float("perspectiveThreshold", options.perspectiveThreshold)
        options.alignAngle = float("alignAngle", options.alignAngle)
        options.minFaceFraction = float("minFaceFraction", options.minFaceFraction)
        options.qualityThreshold = float("qualityThreshold", options.qualityThreshold)
        options.invertTurn = bool("invertTurn", options.invertTurn)
        options.invertTilt = bool("invertTilt", options.invertTilt)
        return options
    }

    private static func map(_ status: LicenseStatus) -> [String: Any] {
        [
            "licensed": status.licensed,
            "level": status.level,
            "levelName": status.levelName,
            "recognition": status.recognition,
            "liveness": status.liveness,
            "label": status.label,
        ]
    }

    private static func map(_ result: ActiveLivenessResult) -> [String: Any] {
        [
            "passed": result.passed,
            "failure": wire(result.failure),
            "passiveScore": result.passiveScore,
            "passivePassed": result.passivePassed,
            "challenges": result.challenges.map { $0.key },
            "outcomes": result.outcomes.map(wire),
            "durationMs": result.durationMs,
        ]
    }

    /// The wire names the web layer and Android share.
    private static func wire(_ failure: ActiveLivenessSession.Failure) -> String {
        switch failure {
        case .none: return "NONE"
        case .spoof: return "SPOOF"
        case .check: return "CHECK"
        case .timeout: return "TIMEOUT"
        case .cancelled: return "CANCELLED"
        }
    }

    private static func wire(_ step: ActiveLivenessSession.StepState) -> String {
        switch step {
        case .pending: return "PENDING"
        case .active: return "ACTIVE"
        case .passed: return "PASSED"
        case .failed: return "FAILED"
        }
    }
}
