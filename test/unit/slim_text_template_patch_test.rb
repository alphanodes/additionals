# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__
require 'action_view/testing/resolvers'

class SlimTextTemplatePatchTest < Additionals::TestCase
  TEXT = %(Tom & Jerry's <b>)

  def test_text_template_shows_text_as_it_is
    assert_equal TEXT, render_slim(:text)
  end

  def test_html_template_escapes_text
    assert_equal 'Tom &amp; Jerry&#39;s &lt;b&gt;', render_slim(:html)
  end

  private

  def render_slim(format)
    resolver = ActionView::FixtureResolver.new "mails/sample.#{format}.slim" => '= text'
    lookup_context = ActionView::LookupContext.new [resolver], formats: [format]
    view = ActionView::Base.with_empty_template_cache.new lookup_context, {}, nil

    view.render template: 'mails/sample', locals: { text: TEXT }
  end
end
