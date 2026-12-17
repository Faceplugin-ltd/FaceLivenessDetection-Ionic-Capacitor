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

  # One engine: facerecognitionsdk.xcframework.
  xc = File.join(__dir__, 'ios/Frameworks/facerecognitionsdk.xcframework')
  unless File.directory?(xc)
    raise Pod::Informative, <<~MSG
      FaceLivenessCapacitor: missing ios/Frameworks/facerecognitionsdk.xcframework.

      Get facerecognitionsdk.xcframework from the
      FaceLivenessDetection-iOS release and drop it in
      ios/Frameworks/, then run `pod install` again.
    MSG
  end
  s.vendored_frameworks = 'ios/Frameworks/facerecognitionsdk.xcframework'
  s.pod_target_xcconfig = {
    'OTHER_LDFLAGS' => '$(inherited) -framework "facerecognitionsdk" -lc++',
  }
end
