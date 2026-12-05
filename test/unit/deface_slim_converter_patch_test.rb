# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class DefaceSlimConverterPatchTest < Additionals::TestCase
  # Deface turns a Slim partial into ERB that escapes, and Rails escapes <%= %> once
  # more: a translation like L'albero showed as L&#39;albero
  def test_slim_partial_escapes_text_once
    erb = Deface::SlimConverter.new(%(p title=text = text\np = safe\np == safe\n)).result
    html = ActionController::Base.render inline: erb,
                                         locals: { text: %(L'albero "x" <b>), safe: '<b>bold</b>'.html_safe }

    assert_equal 2, html.scan('L&#39;albero &quot;x&quot; &lt;b&gt;').size, html
    assert_equal 2, html.scan('<b>bold</b>').size, html
  end
end
