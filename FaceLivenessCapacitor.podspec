require 'json'

package = JSON.parse(File.read(File.join(__dir__, 'package.json')))

Pod::Spec.new do |s|
  s.name = 'FaceLivenessCapacitor'
  s.version = package['version']
  s.summary = package['description']
  s.license = package['license']
  s.homepage = package['repository']['url']
  s.author = package['author']
  s.source = { :git => package['repository']['url'], :tag => s.version.to_s }
  s.source_files = 'ios/Sources/**/*.{swift,h,m,c,cc,mm,cpp}'
  s.ios.deployment_target = '14.0'
  s.dependency 'Capacitor'
  s.swift_version = '5.1'

  # Same engine binaries Face-LivenessDetection-iOS embeds. FacePlugin.xcframework's
  # device slice is FacePPlugin.framework — vendor that name or ld looks for
  # -framework FacePlugin and fails (same as Flutter / React Native).
  frameworks = []
  missing = []
  %w[
    facerecognitionsdk
    FacePluginSDK
    FacePPlugin
    FaceDetect
  ].each do |base|
    root = File.join(__dir__, 'ios/Frameworks')
    fw = File.join(root, "#{base}.framework")
    xc = File.join(root, "#{base}.xcframework")
    slice = File.join(root, 'FacePlugin.xcframework', 'ios-arm64', "#{base}.framework")
    if File.directory?(fw)
      frameworks << "ios/Frameworks/#{base}.framework"
    elsif File.directory?(xc)
      frameworks << "ios/Frameworks/#{base}.xcframework"
    elsif File.directory?(slice)
      frameworks << "ios/Frameworks/FacePlugin.xcframework/ios-arm64/#{base}.framework"
    else
      missing << base
    end
  end

  unless missing.empty?
    raise Pod::Informative, <<~MSG
      FaceLivenessCapacitor: missing engine framework(s) in ios/Frameworks:
        #{missing.join("\n  ")}

      They are the same binaries the native iOS app embeds. Get them from the
      Face-LivenessDetection-iOS release (or the SDK repository) and drop them in
      ios/Frameworks/, then run `pod install` again.
    MSG
  end

  s.vendored_frameworks = frameworks
  s.pod_target_xcconfig = {
    'OTHER_LDFLAGS' => '$(inherited) -framework "facerecognitionsdk" -framework "FacePluginSDK" -framework "FacePPlugin" -framework "FaceDetect" -lc++',
  }
end
