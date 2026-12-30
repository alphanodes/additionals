# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class ViewWikiShowActionDropdownRenderOn < Redmine::Hook::ViewListener
  render_on :view_wiki_show_action_dropdown, inline: '<span class="test-action-dropdown">Hook content</span>'
end

class ViewWikiShowBottomRenderOn < Redmine::Hook::ViewListener
  render_on :view_wiki_show_bottom, inline: '<div class="test-wiki-bottom">Hook content</div>'
end

class ViewWikiFormBottomRenderOn < Redmine::Hook::ViewListener
  render_on :view_wiki_form_bottom, inline: '<div class="test-wiki-form-bottom">Hook content</div>'
end

class ViewWikiIndexBottomRenderOn < Redmine::Hook::ViewListener
  render_on :view_wiki_index_bottom, inline: '<div class="test-wiki-index-bottom">Hook content</div>'
end

class ViewWikiDateIndexBottomRenderOn < Redmine::Hook::ViewListener
  render_on :view_wiki_date_index_bottom, inline: '<div class="test-wiki-date-index-bottom">Hook content</div>'
end

class WikiControllerTest < Additionals::ControllerTest
  WIKI_MACRO_USER_ID = 2

  def setup
    prepare_tests
    EnabledModule.create project_id: 1, name: 'wiki'
  end

  def test_show_with_hook_view_wiki_show_action_dropdown
    Redmine::Hook.add_listener ViewWikiShowActionDropdownRenderOn
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'span.test-action-dropdown', text: 'Hook content'
  end

  def test_show_with_hook_view_wiki_show_bottom
    Redmine::Hook.add_listener ViewWikiShowBottomRenderOn
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.test-wiki-bottom', text: 'Hook content'
  end

  # With the jsToolBar of Redmine 7.0 and the server rendered toolbar of Redmine 7.1
  # (https://www.redmine.org/issues/43259) alike
  def test_edit_offers_the_macro_button_of_the_toolbar
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! title: __method__.to_s

    get :edit,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'head script[src*=?]', 'additionals_wiki_toolbar', 1
    assert_select 'head script[src*=?]', 'additionals_macro_button', 1
    assert_select 'head script', text: /additionalsMacroButton\(\[.*"child_pages".*\]\)/
  end

  # The macro button of Redmine 7.1 offers the same macros (https://www.redmine.org/issues/30986)
  # TODO(Redmine 7.0 EOL): drop the skip
  def test_edit_limits_the_core_macro_button_to_the_offered_macros
    skip 'Redmine 7.0 has no macro button' unless core_macro_button?
    @request.session[:user_id] = WIKI_MACRO_USER_ID

    with_plugin_settings 'additionals', hidden_macros_in_toolbar: ['collapse'] do
      get :edit,
          params: { project_id: 1, id: WikiPage.generate!(title: __method__.to_s).title }
    end

    assert_response :success
    assert_select 'button.jstb_macro'
    assert_select 'button[data-wiki-toolbar-name-param=child_pages]'
    assert_select 'button[data-wiki-toolbar-name-param=collapse]', 0
  end

  # TODO(Redmine 7.0 EOL): drop the skip
  def test_edit_without_offered_macros_has_no_core_macro_button
    skip 'Redmine 7.0 has no macro button' unless core_macro_button?
    @request.session[:user_id] = WIKI_MACRO_USER_ID

    with_plugin_settings 'additionals', hidden_macros_in_toolbar: Redmine::WikiFormatting::Macros.available_macros.keys.map(&:to_s) do
      get :edit,
          params: { project_id: 1, id: WikiPage.generate!(title: __method__.to_s).title }
    end

    assert_response :success
    assert_select 'button.jstb_link'
    assert_select 'button.jstb_macro', 0
  end

  def test_edit_with_hook_view_wiki_form_bottom
    Redmine::Hook.add_listener ViewWikiFormBottomRenderOn
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! title: __method__.to_s

    get :edit,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.test-wiki-form-bottom', text: 'Hook content'
  end

  def test_index_with_hook_view_wiki_index_bottom
    Redmine::Hook.add_listener ViewWikiIndexBottomRenderOn
    @request.session[:user_id] = WIKI_MACRO_USER_ID

    get :index,
        params: { project_id: 1 }

    assert_response :success
    assert_select 'div.test-wiki-index-bottom', text: 'Hook content'
  end

  def test_date_index_with_hook_view_wiki_date_index_bottom
    Redmine::Hook.add_listener ViewWikiDateIndexBottomRenderOn
    @request.session[:user_id] = WIKI_MACRO_USER_ID

    get :date_index,
        params: { project_id: 1 }

    assert_response :success
    assert_select 'div.test-wiki-date-index-bottom', text: 'Hook content'
  end

  def test_show_inline_attachment_image_with_emoji_support
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = wiki_pages :wiki_pages_004
    attachment = attachments :attachments_003

    page.content.update! text: '![](logo.gif)'

    with_plugin_settings 'additionals', legacy_smiley_support: 0,
                                        emoji_support: 1 do
      get :show,
          params: { project_id: 1, id: page.title }

      assert_response :success
      assert_select 'img[src*=?]', "/attachments/download/#{attachment.id}/logo.gif"
    end
  end

  def test_show_inline_attachment_image_with_smiley_support
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = wiki_pages :wiki_pages_004
    attachment = attachments :attachments_003

    page.content.update! text: '![](logo.gif)'

    with_plugin_settings 'additionals', legacy_smiley_support: 1,
                                        emoji_support: 0 do
      get :show,
          params: { project_id: 1, id: page.title }

      assert_response :success
      assert_select 'img[src*=?]', "/attachments/download/#{attachment.id}/logo.gif"
    end
  end

  def test_show_with_youtube_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{youtube(KMU0tzLwhbE)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'iframe[src=?]', '//www.youtube-nocookie.com/embed/KMU0tzLwhbE'
  end

  def test_show_with_meteoblue_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{meteoblue(münchen_deutschland_2867714)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'iframe', src: %r{^https://www\.meteoblue\.com/en/weather/widget/daily/(.*)}
  end

  def test_show_with_vimeo_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{vimeo(142849533)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'iframe[src=?]', '//player.vimeo.com/video/142849533'
  end

  def test_show_with_vimeo_macro_in_link_mode
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{vimeo(142849533, mode=link)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki a.vimeo[href=?]', 'https://vimeo.com/142849533' do
      assert_select 'svg use[href*=?]', 'icon--vimeo'
    end
  end

  def test_show_with_slideshare_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{slideshare(57941706)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'iframe[src=?]', '//www.slideshare.net/slideshow/embed_code/57941706'
  end

  def test_show_with_google_docs_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{google_docs(https://docs.google.com/spreadsheets/d/e/RANDOMCODE/pubhtml)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'iframe[src=?]', 'https://docs.google.com/spreadsheets/d/e/RANDOMCODE/pubhtml?widget=true&headers=false'
  end

  def test_show_with_iframe_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{iframe(https://www.redmine.org/)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'iframe[src=?]', 'https://www.redmine.org/'
  end

  def test_show_with_iframe_macro_with_link
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{iframe(https://www.redmine.org/, with_link=true)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki a.external[href=?]', 'https://www.redmine.org/', text: 'Open in new window'
  end

  def test_show_with_twitter_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{twitter(alphanodes)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'a.twitter'
    assert_select 'a[href=?]', 'https://twitter.com/alphanodes',
                  text: '@alphanodes'

    page.content.text = '{{twitter(@alphanodes)}}'

    assert_save page.content
    get :show,
        params: { project_id: 1, id: page.title }

    assert_select 'a.twitter'
    assert_select 'a[href=?]', 'https://twitter.com/alphanodes',
                  text: '@alphanodes'

    page.content.text = '{{twitter(#alphanodes)}}'

    assert_save page.content
    get :show,
        params: { project_id: 1, id: page.title }

    assert_select 'a.twitter'
    assert_select 'a[href=?]', 'https://twitter.com/hashtag/alphanodes',
                  text: '#alphanodes'
  end

  def test_show_with_reddit_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{reddit(redmine)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'a.reddit'
    assert_select 'a[href=?]', 'https://www.reddit.com/r/redmine',
                  text: 'r/redmine'

    page.content.text = '{{reddit(u/redmine)}}'

    assert_save page.content
    get :show,
        params: { project_id: 1, id: page.title }

    assert_select 'a.reddit'
    assert_select 'a[href=?]', 'https://www.reddit.com/user/redmine',
                  text: 'u/redmine'

    page.content.text = '{{reddit(r/redmine)}}'

    assert_save page.content
    get :show,
        params: { project_id: 1, id: page.title }

    assert_select 'a.reddit'
    assert_select 'a[href=?]', 'https://www.reddit.com/r/redmine',
                  text: 'r/redmine'
  end

  def test_show_last_updated_by_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{last_updated_by}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'span.last-updated-by'
    assert_select 'a[href=?]', '/users/2',
                  text: 'jsmith'
  end

  def test_show_last_updated_at_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{last_updated_at}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'span.last-updated-at'
    assert_select 'a[href=?]', '/projects/ecookbook/activity'
  end

  def test_show_last_updated_at_macro_with_single_argument_reports_usage
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{last_updated_at(ecookbook)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content div.flash.error', text: /The correct usage is \{\{last_updated_at\(/
  end

  def test_show_last_updated_at_macro_for_page_of_other_project
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{last_updated_at(ecookbook, CookBook_documentation)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content .wiki span.last-updated-at'
  end

  # a page in a project the reader cannot see looks the same as a missing one
  def test_show_last_updated_at_macro_for_page_of_invisible_project
    @request.session[:user_id] = 3
    page = WikiPage.generate! content: '{{last_updated_at(onlinestore, Start_page)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content .wiki span.last-updated-at', count: 0
    assert_select '#content .wiki span.macro-not-available', text: '(Wiki page: not available)'
    assert_select '#content .wiki', text: /\{\{last_updated_at/, count: 0
  end

  def test_show_last_updated_at_macro_for_page_without_wiki_permission
    EnabledModule.where(project_id: 2, name: 'wiki').delete_all
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{last_updated_at(onlinestore, Start_page)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content .wiki span.last-updated-at', count: 0
    assert_select '#content .wiki span.macro-not-available', text: '(Wiki page: not available)'
  end

  # The macro output is looked up inside the content on purpose: a plugin may render
  # the same markup elsewhere on the page, so an unanchored selector would match
  # more than once.
  def test_show_recently_updated_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{recently_updated}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div#content div.recently-updated' do
      assert_select 'h3', /Updated pages/
    end
  end

  def test_show_recently_updated_macro_with_custom_title
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{recently_updated(7, title=Recent Changes)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div#content div.recently-updated' do
      assert_select 'h3', /Recent Changes/
    end
  end

  def test_show_recently_updated_macro_without_title_false
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{recently_updated(7, title=false)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div#content div.recently-updated' do
      assert_select 'h3', count: 0
    end
  end

  def test_show_recently_updated_macro_with_limit
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{recently_updated(7, limit=1)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div#content div.recently-updated' do
      assert_select 'ul.wiki-flat li', count: 1
    end
  end

  def test_show_recently_updated_macro_without_limit
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    WikiPage.generate! content: 'another page', title: "#{__method__}_other"
    page = WikiPage.generate! content: '{{recently_updated}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div#content div.recently-updated' do
      assert_select 'ul.wiki-flat li', minimum: 2
    end
  end

  def test_show_recently_updated_macro_without_title_none
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{recently_updated(7, title=none)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div#content div.recently-updated' do
      assert_select 'h3', count: 0
    end
  end

  def test_show_recently_updated_macro_without_title_off
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{recently_updated(7, title=off)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div#content div.recently-updated' do
      assert_select 'h3', count: 0
    end
  end

  def test_show_recently_updated_macro_with_no_pages
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{recently_updated(1)}}',
                              title: __method__.to_s

    # Travel far into the future so no pages are in the "recently updated" range
    travel_to 100.years.from_now do
      get :show,
          params: { project_id: 1, id: page.title }

      assert_response :success
      # When no pages are found, the macro should not render anything (no div.recently-updated)
      assert_select 'div#content div.recently-updated', count: 0
    end
  end

  def test_show_with_members_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{members}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki div.user'
  end

  def test_show_with_members_macro_for_unknown_project
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{members(unknown-project)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki span.macro-not-available', text: '(Project: not available)'
    assert_select 'div.wiki', text: /\{\{members/, count: 0
  end

  def test_show_with_new_issue_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{new_issue}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki a.macro-new-issue'
  end

  def test_show_with_group_users_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{group_users(A Team)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki div.user'
  end

  # a group the reader cannot see looks the same as a missing one
  def test_show_with_group_users_macro_for_invisible_group
    Role.update_all users_visibility: 'members_of_visible_projects'
    @request.session[:user_id] = 3
    page = WikiPage.generate! content: '{{group_users(B Team)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki div.user', count: 0
    assert_select 'div.wiki span.macro-not-available', text: '(Group: not available)'
  end

  def test_show_with_group_users_macro_for_unknown_group
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{group_users(Unknown Team)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki span.macro-not-available', text: '(Group: not available)'
    assert_select 'div.wiki div.flash.error', count: 0
  end

  def test_show_with_projects_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{projects}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki div.additionals-projects tr.project'
  end

  def test_show_with_tabler_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{tabler(car)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'svg.icon-svg.additionals-macro-icon use[href*=?]', 'icon--car'
    assert_select 'div.wiki svg.icon-svg-filled', count: 0
  end

  def test_show_with_fa_alias_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{fa(fas_car)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'svg.icon-svg.additionals-macro-icon use[href*=?]', 'icon--car'
  end

  # A filled icon is a shape without strokes and only shows up when it is filled.
  def test_show_with_tabler_macro_and_repeat
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{tabler(star-filled, repeat=3)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki svg.icon-svg-filled.additionals-macro-icon use[href*=?]', 'icon--star-filled', count: 3
  end

  def test_show_with_tabler_macro_and_repeat_above_the_limit
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{tabler(star-filled, repeat=100)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki svg.additionals-macro-icon use[href*=?]', 'icon--star-filled',
                  count: Additionals::WikiMacros::TablerMacro::MAX_REPEAT
  end

  def test_show_with_tabler_macro_and_invalid_repeat
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{tabler(star-filled, repeat=nonsense)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki svg.additionals-macro-icon use[href*=?]', 'icon--star-filled', count: 1
  end

  # Text and link belong to the group of icons, not to each single one.
  def test_show_with_tabler_macro_and_repeat_with_text_and_link
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{tabler(star-filled, repeat=3, text=3 of 5, link=https://www.redmine.org)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki a[href=?]', 'https://www.redmine.org', count: 1 do
      assert_select 'svg.additionals-macro-icon use[href*=?]', 'icon--star-filled', count: 3
      assert_select 'a', text: /3 of 5/
    end
  end

  def test_show_with_icon_macros_and_links
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    macros = %w[tabler fa]
    { 'https://www.redmine.org' => true,
      '/projects' => true,
      'mailto:info@example.com' => true,
      'tel:+49123' => true,
      'javascript:alert(1)' => false,
      'JavaScript:alert(1)' => false,
      'data:text/html;x' => false,
      'vbscript:x' => false }.each_with_index do |(link, valid), index|
      macros.each do |macro|
        page = WikiPage.generate! content: "{{#{macro}(car, text=Drive, link=#{link})}}", title: "#{__method__}_#{macro}_#{index}"
        get :show, params: { project_id: 1, id: page.title }

        assert_response :success
        assert_select 'div.wiki a[href=?]', link, count: valid ? 1 : 0
        assert_select '#content div.flash.error', text: /No or invalid arguments/, count: valid ? 0 : 1
      end
    end
  end

  def test_show_with_iframe_macro_accepts_web_addresses_only
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    [['http', 'http://example.com/', true],
     ['http', 'https://example.com/', true],
     ['http', '//example.com/', true],
     ['https', '//example.com/', false],
     ['http', 'javascript://example.com/%0aalert(1)', false],
     ['http', 'data://example.com/x', false],
     ['https', 'https://example.com/', true],
     ['https', 'http://example.com/', false],
     ['https', 'javascript://example.com/%0aalert(1)', false]].each_with_index do |(protocol, url, valid), index|
      page = WikiPage.generate! content: "{{iframe(#{url}, with_link=true)}}", title: "#{__method__}_#{index}"
      with_settings protocol: do
        get :show, params: { project_id: 1, id: page.title }
      end

      assert_response :success
      assert_select 'div.wiki iframe[src=?]', url, count: valid ? 1 : 0
      assert_select 'div.wiki a[href=?]', url, count: valid ? 1 : 0
    end
  end

  def test_show_with_projects_macro_links_safe_homepages_only
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{projects}}', title: __method__.to_s
    { 'https://example.com' => 1, 'https://müller.example' => 1, 'javascript:alert(1)' => 0 }.each do |homepage, count|
      projects(:projects_001).update_column :homepage, homepage
      get :show, params: { project_id: 1, id: page.title }

      assert_select 'tr#project-1 td.name', text: /#{Regexp.escape homepage}/
      assert_select 'tr#project-1 a[href=?]', homepage, count:
    end
  end

  def test_show_with_tabler_macro_options
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{tabler(car, color=#ff0000, text=Drive, link=https://www.redmine.org)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'a[href=?][style*=?]', 'https://www.redmine.org', 'color: #ff0000' do
      assert_select 'svg.icon-svg.additionals-macro-icon use[href*=?]', 'icon--car'
      assert_select 'a', text: /Drive/
    end
  end

  def test_show_with_tabler_macro_and_color_name
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{tabler(car, color=red)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki span[style=?]', 'color: red' do
      assert_select 'svg.additionals-macro-icon use[href*=?]', 'icon--car'
    end
  end

  def test_show_with_tabler_macro_and_color_variable
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{tabler(car, color=var(--oc-red-8))}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki span[style=?]', 'color: var(--oc-red-8)'
  end

  # The color ends up in a style attribute, so it must not be able to add
  # further css declarations.
  def test_show_with_tabler_macro_rejects_css_injection_in_color
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{tabler(car, color=red; background:url(https://evil.example/x.png))}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content div.flash.error', text: /No or invalid arguments/
    assert_select 'div.wiki [style*=?]', 'background', count: 0
    assert_select 'div.wiki svg.additionals-macro-icon', count: 0
  end

  def test_show_with_redmine_issue_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{redmine_issue(12066)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'a[href=?]', 'https://www.redmine.org/issues/12066'
  end

  def test_show_with_redmine_issue_with_absolute_url_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{redmine_issue(http://www.redmine.org/issues/12066)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'a[href=?]', 'https://www.redmine.org/issues/12066'
  end

  def test_show_with_redmine_wiki_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{redmine_wiki(RedmineInstall)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'a[href=?]', 'https://www.redmine.org/projects/redmine/wiki/RedmineInstall'
  end

  def test_show_with_redmine_wiki_with_absolute_url_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{redmine_wiki(http://www.redmine.org/projects/redmine/wiki/RedmineInstall)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'a[href=?]', 'https://www.redmine.org/projects/redmine/wiki/RedmineInstall'
  end

  def test_show_with_gist_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{gist(plentz/6737338)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'script[src=?]', 'https://gist.github.com/plentz/6737338.js'
  end

  def test_show_with_cryptocompare_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{cryptocompare(fsyms=BTC;ETH, type=header_v3)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki div.cryptocompare',
                  text: %r{https://widgets\.cryptocompare\.com/serve/v3/coin/header\?fsyms=BTC,ETH&tsyms=EUR}
  end

  def test_show_with_cryptocompare_macro_escapes_option_values
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{cryptocompare(fsym=BTC";alert(1)//)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    # the injected quote must stay inside the JS string literal (escaped), not break out
    assert_not_includes response.body, 'BTC";alert'
    assert_includes response.body, 'BTC\";alert'
  end

  def test_show_with_date_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID

    valid_types = %w[current_date current_date_with_time current_year
                     current_month current_day current_hour current_minute
                     current_weekday current_weeknumber]

    content = +''
    valid_types.each do |type|
      content << "{{date(#{type})}}"
    end

    page = WikiPage.generate! content:,
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki', html: /{{date/, count: 0
    assert_select 'div.wiki span.current-date', count: valid_types.count
    assert_select 'div.wiki span.current-date', User.current.today.cweek.to_s
    assert_select 'div.flash.error', html: /Error executing/, count: 0
  end

  def test_show_with_date_macro_and_invalid_type
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{date(invalid_type_name)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.flash.error', html: /Error executing/
  end

  def test_show_with_date_macro_custom_date
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{date(2017-02-25)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.flash.error', html: /Error executing/, count: 0
  end

  def test_show_with_date_macro_invalid_custom_date
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{date(2017-02-30)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.flash.error', html: /Error executing/
  end

  def test_show_with_asciinema_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{asciinema(113463)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'script[src=?]', '//asciinema.org/a/113463.js'
  end

  def test_show_with_gps_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{gps(48.22346,11.43907)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'span.gps a[href=?]', 'https://maps.google.com/?q=48.22346,11.43907&data=!3m1!1e3'
    assert_select 'span.gps a[href=?]', 'https://www.openstreetmap.org/?mlat=48.22346&mlon=11.43907#map=17/48.22346/11.43907'
    assert_select 'span.gps a[href=?]', 'https://www.google.com/maps/dir/?api=1&destination=48.22346,11.43907'

    page.content.text = '{{gps(48.22346,11.43907, service=osm)}}'

    assert_save page.content

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'span.gps a[href=?]', 'https://www.openstreetmap.org/?mlat=48.22346&mlon=11.43907#map=17/48.22346/11.43907'
  end

  def test_show_user_with_current_user
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{user(current_user)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content a.user.active[href=?]', '/users/2',
                  text: 'John Smith'
  end

  def test_show_user_with_current_user_as_text
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{user(current_user, text=true)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content span.user.active', text: 'John Smith'
  end

  def test_show_user_with_id
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{user(1)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content a[href=?]', '/users/1',
                  text: 'Redmine Admin'
  end

  def test_show_user_with_id_fullname
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{user(1, format=firstname_lastname)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content a.user', text: 'Redmine Admin'
    assert_select '#content a[href=?]', '/users/1',
                  text: 'Redmine Admin'
  end

  def test_show_user_with_name
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{user(jsmith)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content a[href=?]', '/users/2',
                  text: 'John Smith'
  end

  def test_show_user_with_name_fullname
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{user(jsmith, format=firstname_lastname, avatar=true)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content a.user', text: 'John Smith'
    assert_select '#content a[href=?]', '/users/2',
                  text: 'John Smith'
  end

  def test_show_user_with_unknown_user
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{user(unknown_login)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content span.macro-not-available', text: '(User: not available)'
    assert_select '#content .wiki', text: /\{\{user/, count: 0
  end

  def test_show_with_attachment_link_macro
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{attachment_link(15)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content a[href=?]', '/attachments/15', text: 'private.diff'
  end

  def test_show_with_attachment_link_macro_without_permission
    @request.session[:user_id] = 6
    page = WikiPage.generate! content: '{{attachment_link(15)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content a[href=?]', '/attachments/15', text: 'private.diff', count: 0
    assert_select '#content span.macro-not-available', text: '(File: not available)'
  end

  def test_show_with_attachment_link_macro_without_id_reports_usage
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{attachment_link}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content div.flash.error', text: /attachment_link\(<attachment_id>\)/
    assert_select '#content span.macro-not-available', count: 0
  end

  def test_show_with_attachment_link_macro_with_non_numeric_id_reports_usage
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{attachment_link(abc)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content div.flash.error', text: /attachment_link\(<attachment_id>\)/
    assert_select '#content span.macro-not-available', count: 0
  end

  def test_show_with_attachment_link_macro_for_unknown_attachment
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{attachment_link(999999)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content span.macro-not-available', text: '(File: not available)'
    assert_select '#content div.flash.error', count: 0
  end

  def test_show_with_attachment_link_macro_download_option
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: "{{attachment_link(15, download=true, text=Download)}}\n\n" \
                                       '{{attachment_link(15, download=false, text=Page)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content div.wiki a[href=?]', '/attachments/download/15/private.diff', text: 'Download'
    assert_select '#content div.wiki a[href=?]', '/attachments/15', text: 'Page'
  end

  def test_show_with_members_macro_skips_members_with_only_hidden_roles
    hidden_role = Role.generate! name: 'Hidden macro role', users_visibility: 'members_of_visible_projects', hide: true
    hidden_member = User.generate! firstname: 'Hidden', lastname: 'Member'
    Member.create! principal: hidden_member, project_id: 1, role_ids: [hidden_role.id]
    @request.session[:user_id] = 3
    page = WikiPage.generate! content: '{{members(ecookbook)}}', title: __method__.to_s

    get :show, params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki div.users', text: /Hidden Member/, count: 0
  end

  def test_show_with_members_macro_skips_subproject_members_with_only_hidden_roles
    hidden_role = Role.generate! name: 'Hidden macro role', users_visibility: 'members_of_visible_projects', hide: true
    hidden_member = User.generate! firstname: 'Hidden', lastname: 'Submember'
    Member.create! principal: hidden_member, project_id: 3, role_ids: [hidden_role.id]
    @request.session[:user_id] = 3
    page = WikiPage.generate! content: '{{members(ecookbook)}}', title: __method__.to_s

    get :show, params: { project_id: 1, id: page.title }

    assert_select 'div.wiki div.users', text: /Hidden Submember/, count: 0
  end

  def test_show_with_members_macro_does_not_name_hidden_roles
    hidden_role = Role.generate! name: 'Hidden macro role', users_visibility: 'members_of_visible_projects', hide: true
    Member.find_by(user_id: 2, project_id: 1).roles << hidden_role
    @request.session[:user_id] = 3
    page = WikiPage.generate! content: '{{members(ecookbook)}}', title: __method__.to_s

    get :show, params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki div.users', text: /Hidden macro role/, count: 0
  end

  def test_show_with_members_macro_names_hidden_roles_with_permission
    hidden_role = Role.generate! name: 'Hidden macro role', users_visibility: 'members_of_visible_projects', hide: true
    Member.find_by(user_id: 2, project_id: 1).roles << hidden_role
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{members(ecookbook)}}', title: __method__.to_s

    get :show, params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki div.users', text: /Hidden macro role/
  end

  def test_show_with_members_macro_with_sum_option
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: "{{members(with_sum=true)}}\n\n{{members(with_sum=false)}}",
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select 'div.wiki div.users', count: 2
    assert_select 'div.wiki div.users h3', count: 1
    assert_select 'div.wiki div.users:first-of-type h3', text: /\AMembers \(\d+\)/
  end

  def test_show_with_projects_macro_with_create_issue_option
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: "{{projects(title=Alpha, with_create_issue=true)}}\n\n" \
                                       '{{projects(title=Beta, with_create_issue=false)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    with_link, without_link = css_select 'div.wiki div.additionals-projects'

    assert_match(/\AAlpha/, with_link.at_css('h3').text)
    assert with_link.at_css('a.icon-add[href="/projects/ecookbook/issues/new"]')
    assert_match(/\ABeta/, without_link.at_css('h3').text)
    assert_empty without_link.css('a.icon-add')
  end

  def test_show_user_with_avatar_option
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: "{{user(jsmith, avatar=true)}}\n\n{{user(admin, avatar=false)}}",
                              title: __method__.to_s

    with_settings gravatar_enabled: '0' do
      get :show,
          params: { project_id: 1, id: page.title }
    end

    assert_response :success
    assert_select '#content div.wiki a[href=?]', '/users/1', text: 'Redmine Admin'
    assert_select '#content div.wiki .avatar', count: 1
    assert_select '#content div.wiki span.avatar', text: 'JS'
  end

  def test_show_user_with_text_false
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{user(current_user, text=false)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content a.user.active[href=?]', '/users/2', text: 'John Smith'
    assert_select '#content span.user.active', count: 0
  end

  def test_show_user_with_format_system
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{user(jsmith, format=system)}}',
                              title: __method__.to_s

    with_settings user_format: 'lastname_firstname' do
      get :show,
          params: { project_id: 1, id: page.title }
    end

    assert_response :success
    assert_select '#content div.wiki a[href=?]', '/users/2', text: 'Smith John'
  end

  def test_show_with_meteoblue_macro_flags
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    content = "{{meteoblue(münchen_deutschland_2867714)}}\n\n" \
              '{{meteoblue(münchen_deutschland_2867714, pictoicon=false, maxtemperature=false, ' \
              'mintemperature=false, precipitation=false, precipitationprobability=false, spot=false, ' \
              'pressure=true, uv=true)}}'
    page = WikiPage.generate! content:, title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    default_src, switched_src = css_select('div.wiki iframe').pluck 'src'

    assert switched_src.start_with?('https://www.meteoblue.com/en/weather/widget/daily/m%C3%BCnchen_deutschland_2867714?')
    %w[pictoicon maxtemperature mintemperature precipitation precipitationprobability spot].each do |flag|
      assert_includes default_src, "&#{flag}=1"
      assert_includes switched_src, "&#{flag}=0"
    end
    %w[windspeed windgust winddirection uv humidity pressure].each do |flag|
      assert_includes default_src, "&#{flag}=0"
    end
    assert_includes switched_src, '&pressure=1'
    assert_includes switched_src, '&uv=1'
  end

  def test_show_with_meteoblue_macro_follows_effective_locale
    users(:users_002).update_column :language, ''
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{meteoblue(münchen_deutschland_2867714)}}',
                              title: __method__.to_s

    { 'en' => 'https://www.meteoblue.com/en/weather/widget/daily/',
      'de' => 'https://www.meteoblue.com/de/wetter/widget/daily/' }.each do |language, url|
      with_settings default_language: language do
        get :show,
            params: { project_id: 1, id: page.title }
      end

      assert_response :success
      assert_select 'div.wiki iframe[src^=?]', url
    end
  end

  def test_show_with_gmap_macro_in_place_mode
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{gmap(mode=place, q=Eiffel Tower)}}',
                              title: __method__.to_s

    with_plugin_settings 'additionals', google_maps_api_key: 'test-key' do
      get :show,
          params: { project_id: 1, id: page.title }
    end

    assert_response :success
    assert_select 'div.wiki iframe[src=?]',
                  'https://www.google.com/maps/embed/v1/place?key=test-key&q=Eiffel%20Tower'
  end

  def test_show_with_gmap_macro_with_way_mode
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{gmap(mode=directions, origin=Munich, destination=Arco, way_mode=bicycling)}}',
                              title: __method__.to_s

    with_plugin_settings 'additionals', google_maps_api_key: 'test-key' do
      get :show,
          params: { project_id: 1, id: page.title }
    end

    assert_response :success
    assert_select 'div.wiki iframe[src=?]',
                  'https://www.google.com/maps/embed/v1/directions?key=test-key&destination=Arco&origin=Munich&mode=bicycling'
  end

  def test_show_with_gps_macro_without_coordinates_reports_usage
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: '{{gps(48.22346)}}',
                              title: __method__.to_s

    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
    assert_select '#content div.flash.error', text: /The correct usage is \{\{gps\(/
  end

  def test_show_with_gps_macro_with_several_points
    show_gps_macro "{{gps\nParking 49.60199, 11.59929\nMain <b>wall</b>: 49.597133, 11.601983\n}}", __method__

    assert_select '.gps-points span.gps', count: 2
    assert_select '.gps-points span.gps', text: /\AParking: OSM/
    assert_select '.gps-points span.gps', text: %r{\AMain <b>wall</b>: OSM}
    assert_select '.gps-points a[href=?]', 'https://www.google.com/maps/dir/?api=1&destination=49.60199,11.59929'
    assert_select '.gps-map', count: 0
  end

  def test_show_with_gps_macro_with_map
    show_gps_macro "{{gps(map=400)\nParkplatz 49.60199, 11.59929\n-33.5, 151\n}}", __method__

    assert_select '.gps-points span.gps', count: 2
    assert_select 'script[type=module][src*=?]', 'gps_map_controller', count: 1
    assert_select '.gps-map[data-controller="gps-map"]', count: 1 do |elements|
      assert_equal '--gps-map-height: 400px', elements.first['style']
      assert_equal [{ 'name' => 'Parkplatz', 'lat' => 49.60199, 'lon' => 11.59929, 'parking' => true },
                    { 'name' => '', 'lat' => -33.5, 'lon' => 151.0, 'parking' => false }],
                   JSON.parse(elements.first['data-gps-map-points-value'])
      assert_equal %w[OpenStreetMap OpenTopoMap],
                   JSON.parse(elements.first['data-gps-map-layers-value']).pluck('name')
    end
  end

  def test_show_with_gps_macro_with_map_of_a_single_point
    show_gps_macro '{{gps(49.60199, 11.59929, name=Office, map=true)}}', __method__

    assert_select '.gps-points span.gps', text: /\AOffice: OSM/, count: 1
    assert_select '.gps-map[style=?]', '--gps-map-height: 300px', count: 1
  end

  def test_show_with_gps_macro_with_map_layer
    show_gps_macro '{{gps(49.60199, 11.59929, map=true, map_layer=topo)}}', __method__

    assert_select '.gps-map' do |elements|
      assert_equal %w[OpenTopoMap OpenStreetMap],
                   JSON.parse(elements.first['data-gps-map-layers-value']).pluck('name')
    end
  end

  def test_show_with_gps_macro_with_unknown_map_layer
    show_gps_macro '{{gps(49.60199, 11.59929, map=true, map_layer=mars)}}', __method__

    assert_select '.gps-map', count: 0
    assert_select 'div.flash.error', text: /unknown map_layer used, available: osm, topo, bayern/
  end

  def test_show_with_gps_macro_without_map_if_turned_off
    show_gps_macro '{{gps(49.60199, 11.59929, map=false)}}', __method__

    assert_select 'span.gps', count: 1
    assert_select '.gps-map', count: 0
    assert_select 'script[src*=?]', 'gps_map_controller', count: 0
  end

  def test_show_with_gps_macro_with_several_points_and_bavaria
    Redmine::Configuration.with 'gps_macro_with_bavaria_only' => true do
      show_gps_macro "{{gps(map=true)\nParkplatz 49.60199, 11.59929\nFels 49.597133, 11.601983\n}}", __method__
    end

    assert_select '.gps-points span.gps', text: 'Parkplatz: OSM Gmap Bayern Wandern Route', count: 1
    assert_select '.gps-points span.gps', text: 'Fels: OSM Gmap Bayern Wandern Route', count: 1
  end

  def test_gps_macro_draws_maps_on_pages_only
    gps = Additionals::WikiMacros::GpsMacro
    supported = lambda do |format, xhr: false|
      request = Struct.new(:format, :xhr?).new Mime[format], xhr
      gps.map_supported? Struct.new(:controller).new(Struct.new(:request).new(request))
    end

    assert supported.call(:html)
    assert supported.call(:js, xhr: true)
    assert_not supported.call(:pdf)
    assert_not supported.call(:atom)
    assert_not gps.map_supported?(Struct.new(:controller).new(nil))
  end

  def test_pdf_with_gps_macro_with_map
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: "{{gps(map=true)\nParkplatz 49.60199, 11.59929\n}}",
                              title: __method__.to_s
    Additionals::WikiMacros::GpsMacro.expects(:render_map).never

    get :show,
        params: { project_id: 1, id: page.title, format: 'pdf' }

    assert_response :success
    assert_equal 'application/pdf', @response.media_type
  end

  def test_preview_with_gps_macro_with_map
    @request.session[:user_id] = WIKI_MACRO_USER_ID

    post :preview,
         params: { project_id: 1, id: 'New_page', content: { text: '{{gps(49.60199, 11.59929, map=true)}}' } },
         xhr: true

    assert_response :success
    assert_select '.gps-map', count: 1
  end

  def test_mail_with_gps_macro_with_map
    issue = Issue.generate! description: "{{gps(map=true)\nParkplatz 49.60199, 11.59929\n}}"
    html = Mailer.issue_add(users(:users_002), issue).html_part.body.to_s

    assert_includes html, 'gps-points'
    assert_not_includes html, 'gps-map'
  end

  def test_show_with_gps_macro_with_map_and_service
    show_gps_macro '{{gps(49.60199, 11.59929, service=osm, map=true)}}', __method__

    assert_select '.gps-map', count: 1
    assert_select 'span.gps a', count: 1, text: 'OSM'
  end

  def test_show_with_gps_macro_with_map_and_unknown_service
    show_gps_macro '{{gps(49.60199, 11.59929, service=nope, map=true)}}', __method__

    assert_select 'div.flash.error', text: /unknown service used/
  end

  def test_show_with_gps_macro_without_any_offered_map
    with_plugin_settings 'additionals', gps_map_layers: [] do
      show_gps_macro '{{gps(49.60199, 11.59929, map=true)}}', __method__
    end

    assert_select '.gps-map', count: 0
    assert_select 'span.gps', count: 1
  end

  def test_gps_macro_takes_only_parking_spaces_for_parking
    points = Additionals::WikiMacros::GpsMacro.parse_points "Parkplatz 1, 1\nParking: 1, 1\nPark am See 1, 1\nPark 1, 1"

    assert_equal [true, true, false, false], points.map(&:parking?)
  end

  def test_show_with_gps_macro_names_a_line_without_coordinates
    show_gps_macro "{{gps\nParking 49.60199, 11.59929\nMain wall 149.5, 11.6\n}}", __method__

    assert_select '#content div.flash.error', text: /"Main wall 149.5, 11.6" is not a point/
    assert_select '.gps-points', count: 0
  end

  private

  def show_gps_macro(text, name)
    @request.session[:user_id] = WIKI_MACRO_USER_ID
    page = WikiPage.generate! content: text, title: name.to_s
    get :show,
        params: { project_id: 1, id: page.title }

    assert_response :success
  end

  def core_macro_button?
    defined?(Redmine::WikiToolbar) && Redmine::WikiToolbar.respond_to?(:macros)
  end
end
