# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

class AdditionalsAssetLoaderHelperTest < Additionals::HelperTest
  include AdditionalsAssetLoaderHelper

  def test_emits_javascript_include_tag_for_js_package
    html = additionals_library_load :chartjs_matrix

    assert_match(/<script\b/, html)
    assert_match(/src=.+chartjs-chart-matrix\.min/, html)
    assert_match %r{/plugin_assets/additionals/}, html
  end

  def test_emits_both_css_and_js_for_select_fields
    html = additionals_library_load :select_fields

    assert_match(/<link\b/, html)
    assert_match(/href=.+tom-select/, html)
    assert_match(/<script\b/, html)
    assert_match(/src=.+tom-select\.complete/, html)
  end

  def test_chartjs_meta_emits_core_and_three_plugins
    html = additionals_library_load :chartjs_meta

    assert_match(/src=.+chart\.umd/, html)
    assert_match(/src=.+chartjs-plugin-colorschemes/, html)
    assert_match(/src=.+chartjs-plugin-datalabels/, html)
    assert_match(/src=.+chartjs-plugin-annotation/, html)
  end

  def test_accepts_array_and_concatenates_packages
    html = additionals_library_load %i[chartjs_matrix sortable]

    assert_match(/src=.+chartjs-chart-matrix/, html)
    assert_match(/src=.+sortable\.min/, html)
  end

  def test_deduplicates_within_a_single_call_via_registry
    # chartjs_meta already pulls in chartjs's colorschemes; an explicit
    # chartjs_colorschemes alongside should not produce a second tag.
    html = additionals_library_load %i[chartjs_meta chartjs_colorschemes]
    occurrences = html.scan('chartjs-plugin-colorschemes').size

    assert_equal 1, occurrences
  end

  def test_deduplicates_across_calls_within_same_request
    first = additionals_library_load :chartjs_matrix
    second = additionals_library_load :chartjs_matrix

    assert_match(/src=.+chartjs-chart-matrix/, first)
    assert_equal '', second.to_s
  end

  def test_returns_html_safe_string
    html = additionals_library_load :chartjs_matrix

    assert_predicate html, :html_safe?
  end

  def test_emits_stylesheet_with_registered_plugin_path
    Additionals::LibraryRegistry.register(
      :test_counter,
      [Additionals::LibraryRegistry::Asset.new(type: :css, path: 'my-counter', plugin: 'redmine_test')]
    )
    html = additionals_library_load :test_counter

    assert_match(/<link\b/, html)
    assert_match %r{/plugin_assets/redmine_test/.*my-counter}, html
  ensure
    Additionals::LibraryRegistry.send(:registered).delete :test_counter
  end

  # loadLibrary skips an asset the page has already, so both must name it alike
  def test_library_url_matches_the_included_script
    src = additionals_library_load(:chartjs_matrix)[/src="([^"]+)"/, 1]

    assert_equal src, additionals_library_urls[:chartjs_matrix].first[:url]
  end

  def test_library_url_of_a_stylesheet_matches_the_included_link
    href = additionals_library_load(:select_fields)[/href="([^"]+)"/, 1]

    assert_equal href, additionals_library_urls[:select_fields].first[:url]
  end

  def test_library_urls_keep_the_order_of_a_package
    types = additionals_library_urls[:select_fields].pluck :type

    assert_equal %i[css css js js], types
  end
end
