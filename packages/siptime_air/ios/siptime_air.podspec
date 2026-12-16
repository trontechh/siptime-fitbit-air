Pod::Spec.new do |s|
  s.name             = 'siptime_air'
  s.version          = '0.4.0'
  s.summary          = 'Siptime reminder delivery for Flutter.'
  s.description      = <<-DESC
Siptime reminder delivery for Flutter.
                       DESC
  s.homepage         = 'https://github.com/trontechh/siptime-fitbit-air'
  s.license          = { :file => '../LICENSE' }
  s.author           = 'Siptime contributors'
  s.source           = { :path => '.' }
  s.source_files = 'siptime_air/Sources/siptime_air/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  s.resource_bundles = {'siptime_air_privacy' => ['siptime_air/Sources/siptime_air/PrivacyInfo.xcprivacy']}
end
