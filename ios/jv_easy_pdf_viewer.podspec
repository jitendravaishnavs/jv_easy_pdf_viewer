#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint jv_easy_pdf_viewer.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'jv_easy_pdf_viewer'
  s.version          = '1.4.0'
  s.summary          = 'A simple and customizable PDF viewer for Flutter.'
  s.description      = <<-DESC
A Flutter plugin that renders PDF pages natively on Android and iOS and
exposes them as ordinary Flutter widgets. Supports loading from asset,
file, URL and raw bytes; includes a prebuilt viewer with in-document text
search powered by PDFKit on iOS.
                       DESC
  s.homepage         = 'https://github.com/jitendravaishnavs/jv_easy_pdf_viewer'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Jitendra vaishnav' => 'jitendravaishnav763@gmail.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'jv_easy_pdf_viewer/Sources/jv_easy_pdf_viewer/**/*.{h,m}'
  s.public_header_files = 'jv_easy_pdf_viewer/Sources/jv_easy_pdf_viewer/include/**/*.h'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  s.resource_bundles = {'jv_easy_pdf_viewer_privacy' => ['jv_easy_pdf_viewer/Sources/jv_easy_pdf_viewer/PrivacyInfo.xcprivacy']}
end
