require 'json'
require 'fileutils'
require 'minitest/autorun'
require 'tmpdir'
require_relative '../imgly_traits'

LIST = File.expand_path('../../../../../../packages/image-codecs/descriptors/traits.json', __dir__)

class ImglyTraitsTest < Minitest::Test
  # The podspecs depend on what `dependencies` answers. The bare pod brings its default subspecs: every trait.
  def test_absent_means_all
    assert_equal ['IMGLYTraits'], ImglyTraits.dependencies(nil, LIST)
  end

  def test_empty_list_means_core_only
    assert_equal ['IMGLYTraits/Core'], ImglyTraits.dependencies([], LIST)
  end

  def test_single_id
    assert_equal %w[Core image_qoi_decode], ImglyTraits.subspecs(['image_qoi_decode'], LIST)
  end

  def test_aggregate_expands_to_both_directions
    assert_equal %w[Core image_tiff_decode image_tiff_encode], ImglyTraits.subspecs(['image_tiff'], LIST)
  end

  def test_duplicates_collapse
    assert_equal %w[Core image_tiff_decode image_tiff_encode],
                 ImglyTraits.subspecs(%w[image_tiff image_tiff_decode], LIST)
  end

  # `defaults` is every trait that iOS has, as the bare pod's default subspecs. HEIC is built into IMGLYEngine there.
  def test_defaults_expands_to_every_ios_trait
    list = JSON.parse(File.read(LIST))
    all = list.select { |t| t['direction'] && t['platforms'].include?('ios') && !t.key?('builtIn') }.map { |t| t['id'] }
    assert_equal ['Core'] + all, ImglyTraits.subspecs(['defaults'], LIST)
    assert_equal ['Core'] + all, ImglyTraits.subspecs(%w[defaults image_tiff], LIST)
    refute_includes all, 'image_heic_decode'
  end

  # On iOS the engine decodes HEIC itself: its id stays valid, so a list shared with Android keeps working, and names
  # an empty subspec.
  def test_heic_is_built_in_on_ios_and_its_id_stays_valid
    heic = JSON.parse(File.read(LIST)).find { |t| t['id'] == 'image_heic_decode' }
    assert_includes heic['builtIn'], 'ios'
    assert_equal %w[Core image_heic_decode], ImglyTraits.subspecs(['image_heic_decode'], LIST)
    assert_equal %w[Core image_heic_decode], ImglyTraits.subspecs(['image_heic'], LIST)
  end

  def test_unknown_id_names_valid_ids
    error = assert_raises(RuntimeError) { ImglyTraits.subspecs(['image_tif_decode'], LIST) }
    assert_match(/image_tif_decode/, error.message)
    assert_match(/Valid ids: .*image_tiff_decode/, error.message)
  end

  def test_copies_in_both_wrappers_are_identical
    apps = File.expand_path('../../../../..', __dir__)
    copies = %w[
      cesdk_flutter/plugins/imgly_editor/ios cesdk_flutter/plugins/imgly_camera/ios
      cesdk_react_native/modules/editor-react-native cesdk_react_native/modules/camera-react-native
    ].map { |dir| File.read(File.join(apps, dir, 'imgly_traits.rb')) }
    assert_equal 1, copies.uniq.size
  end

  def test_packaged_copy_resolves_ids_outside_the_monorepo
    scripts = File.expand_path('../../../../scripts', __dir__)
    Dir.mktmpdir do |package|
      FileUtils.cp(File.expand_path('../imgly_traits.rb', __dir__), package)
      assert system('bash', File.join(scripts, 'copy_traits_list.sh'), package)
      assert File.exist?(File.join(package, 'traits.json'))
      assert_equal File.join(package, 'traits.json'), ImglyTraits.list_path(package)
      assert_equal %w[Core image_qoi_decode], ImglyTraits.subspecs(['image_qoi_decode'], ImglyTraits.list_path(package))
    end
  end
end
