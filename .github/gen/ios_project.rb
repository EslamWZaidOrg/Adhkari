# One-time: adds the app's own files, the widget target and the flavors to the
# project that "flutter create" made.
require 'xcodeproj'

project = Xcodeproj::Project.open('ios/Runner.xcodeproj')
runner = project.targets.find { |t| t.name == 'Runner' }
runner_group = project.main_group['Runner']
team = 'X3TKP7QDFT'

%w[PlatformPlugin.swift LocationPlugin.swift CompassPlugin.swift].each do |name|
  runner.source_build_phase.add_file_reference(runner_group.new_reference(name))
end
runner_group.new_reference('Runner.entitlements')
(['PrivacyInfo.xcprivacy'] + %w[Sounds/adhkar_tone.wav Sounds/prayer_tone.wav]).each do |name|
  runner.resources_build_phase.add_file_reference(runner_group.new_reference(name))
end
strings = runner_group.new_variant_group('InfoPlist.strings')
%w[ar en].each do |language|
  file = strings.new_reference("#{language}.lproj/InfoPlist.strings")
  file.name = language
end
runner.resources_build_phase.add_file_reference(strings)
project.root_object.development_region = 'ar'
project.root_object.known_regions = (project.root_object.known_regions + %w[ar en]).uniq

# Content is made from content/adhkar.json before Flutter packs the assets.
bundle = runner.new_shell_script_build_phase('Bundle content')
bundle.shell_script = <<~SH
  set -e
  case "$CONFIGURATION" in
    *-prod) flavor=prod ;;
    *) flavor=dev ;;
  esac
  cd "$FLUTTER_APPLICATION_PATH"
  "$FLUTTER_ROOT/bin/cache/dart-sdk/bin/dart" run tool/bundle_content.dart "$flavor"
SH
bundle.always_out_of_date = '1'
runner.build_phases.move(bundle, 0)

runner.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'app.adhkari.ios'
  s['CODE_SIGN_ENTITLEMENTS'] = 'Runner/Runner.entitlements'
  s['DEVELOPMENT_TEAM'] = team
  s['TARGETED_DEVICE_FAMILY'] = '1'
end
project.build_configurations.each do |c|
  c.build_settings['TARGETED_DEVICE_FAMILY'] = '1' if c.build_settings['TARGETED_DEVICE_FAMILY']
end

widget = project.new_target(:app_extension, 'WirdWidget', :ios, '15.0')
group = project.main_group.new_group('WirdWidget', 'WirdWidget')
widget.source_build_phase.add_file_reference(group.new_reference('WirdWidget.swift'))
widget.resources_build_phase.add_file_reference(group.new_reference('PrivacyInfo.xcprivacy'))
group.new_reference('Info.plist')
group.new_reference('WirdWidget.entitlements')

# The version numbers of the widget must be those of the app.
bases = runner.build_configurations.to_h { |c| [c.name, c.base_configuration_reference] }
widget.build_configurations.each do |c|
  c.base_configuration_reference = bases[c.name] || bases['Release']
  c.build_settings.merge!(
    'PRODUCT_BUNDLE_IDENTIFIER' => 'app.adhkari.ios.widget',
    'PRODUCT_NAME' => '$(TARGET_NAME)',
    'INFOPLIST_FILE' => 'WirdWidget/Info.plist',
    'GENERATE_INFOPLIST_FILE' => 'NO',
    'CODE_SIGN_ENTITLEMENTS' => 'WirdWidget/WirdWidget.entitlements',
    'CODE_SIGN_STYLE' => 'Automatic',
    'DEVELOPMENT_TEAM' => team,
    'SWIFT_VERSION' => '5.0',
    'IPHONEOS_DEPLOYMENT_TARGET' => '15.0',
    'TARGETED_DEVICE_FAMILY' => '1',
    'SKIP_INSTALL' => 'YES',
    'APPLICATION_EXTENSION_API_ONLY' => 'YES',
    'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
  )
end
unless widget.build_configurations.any? { |c| c.name == 'Profile' }
  release = widget.build_configurations.find { |c| c.name == 'Release' }
  profile = project.new(Xcodeproj::Project::Object::XCBuildConfiguration)
  profile.name = 'Profile'
  profile.build_settings = Marshal.load(Marshal.dump(release.build_settings))
  profile.base_configuration_reference = bases['Profile']
  widget.build_configuration_list.build_configurations << profile
end

runner.add_dependency(widget)
embed = runner.new_copy_files_build_phase('Embed Foundation Extensions')
embed.symbol_dst_subfolder_spec = :plug_ins
file = embed.add_file_reference(widget.product_reference)
file.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
# Before Flutter's "Thin Binary", or Xcode sees a cycle.
thin = runner.build_phases.find { |p| p.respond_to?(:name) && p.name == 'Thin Binary' }
runner.build_phases.move(embed, runner.build_phases.index(thin)) if thin

# The flavors "dev" and "prod", as Flutter expects them.
lists = [project.build_configuration_list] + project.targets.map(&:build_configuration_list)
lists.each do |list|
  originals = list.build_configurations.to_a.select { |c| %w[Debug Release Profile].include?(c.name) }
  originals.each do |original|
    %w[dev prod].each do |flavor|
      copy = project.new(Xcodeproj::Project::Object::XCBuildConfiguration)
      copy.name = "#{original.name}-#{flavor}"
      copy.build_settings = Marshal.load(Marshal.dump(original.build_settings))
      copy.base_configuration_reference = original.base_configuration_reference
      id = copy.build_settings['PRODUCT_BUNDLE_IDENTIFIER']
      if flavor == 'dev' && id&.start_with?('app.adhkari.ios') && !id.end_with?('RunnerTests')
        copy.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = id.sub('app.adhkari.ios', 'app.adhkari.ios.dev')
      end
      list.build_configurations << copy
    end
  end
end
project.save

schemes = 'ios/Runner.xcodeproj/xcshareddata/xcschemes'
template = File.read("#{schemes}/Runner.xcscheme")
%w[dev prod].each do |flavor|
  File.write("#{schemes}/#{flavor}.xcscheme",
             template.gsub(/buildConfiguration = "(Debug|Release|Profile)"/) { "buildConfiguration = \"#{Regexp.last_match(1)}-#{flavor}\"" })
end

storyboard = 'ios/Runner/Base.lproj/LaunchScreen.storyboard'
File.write(storyboard, File.read(storyboard).sub(/<color key="backgroundColor" red="1" green="1" blue="1"/,
                                                 '<color key="backgroundColor" red="0.969" green="0.953" blue="0.922"'))
