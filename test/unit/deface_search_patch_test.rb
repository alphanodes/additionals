# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class DefaceSearchPatchTest < Additionals::TestCase
  OVERRIDE_NAME = 'additionals-issue-attachments'

  def test_overrides_apply_to_the_html_template
    assert_includes override_names(format: :html), OVERRIDE_NAME
  end

  # issues/show.pdf.erb has the same path, but none of the anchors of the page
  def test_overrides_do_not_apply_to_templates_of_other_formats
    assert_empty override_names(format: :pdf)
    assert_empty override_names(format: :js)
  end

  # Deface asks this way for the digest of a template, which has to stay the same
  def test_all_overrides_without_a_format
    assert_includes override_names, OVERRIDE_NAME
  end

  private

  def override_names(**)
    Deface::Override.find(virtual_path: 'issues/show', **).map(&:name)
  end
end
