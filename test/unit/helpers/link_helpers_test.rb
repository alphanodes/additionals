# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

# The link helpers of redmine_plugin_kit as views see them, extended by Additionals::Helpers
class LinkHelpersTest < Additionals::TestCase
  def test_addresses_with_other_schemes_are_no_links
    view = ApplicationController.helpers
    url = 'javascript:alert(1)//http://example.com'

    assert_equal 'Name', view.link_to_external('Name', url)
    assert_no_match(/<a/, view.link_to_url(url))
  end

  def test_other_addresses_are_links
    view = ApplicationController.helpers

    assert_match %r{<a [^>]*href="https://example.com"}, view.link_to_external('Name', 'https://example.com')
    assert_match %r{<a [^>]*href="/projects"}, view.link_to_external('Name', '/projects')
    assert_match(/>example.com</, view.link_to_url('https://example.com'))
  end
end
