# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class ApiExtensionsTest < Additionals::TestCase
  # Templates no plugin extends, so the extensions of installed plugins stay out
  INDEX = 'api_extensions_test/index'
  SHOW = 'api_extensions_test/show'

  # As core's groups/index.api.rsb writes the groups
  GROUPS_INDEX = lambda do |api, groups|
    api.array :groups do
      groups.each do |group|
        api.group do
          api.id group.id
          api.name group.lastname
          api.array :custom_fields do
            api.custom_field id: 1, name: 'Field'
          end
        end
      end
    end
  end

  def setup
    super
    # Groups have no fixture accessor of their own, users() finds users only
    @groups = Group.where(id: [10, 11]).order(:id).to_a
  end

  def test_builder_stays_without_extension
    builder = Object.new

    # No plugin extends this template
    assert_same builder, ApiExtensions.wrap(builder, build_redmine_view, INDEX)
  end

  def test_builder_behind_the_proxy
    builder = Redmine::Views::Builders::Xml.new ActionDispatch::TestRequest.create, ActionDispatch::TestResponse.create
    extension = Class.new(ApiExtensions::Base) { node INDEX, 'groups/group', records: :@groups }

    ApiExtensions.with_extensions extension do
      assert_same builder, ApiExtensions.builder(ApiExtensions.wrap(builder, build_redmine_view, INDEX))
    end
    assert_same builder, ApiExtensions.builder(builder)
  end

  def test_add_to_every_record_of_a_list_in_json_and_xml
    extension = group_extension do
      define_method :add do |api, group|
        api.marker "group #{group.id}"
      end
    end

    json = render_index 'json', extension

    assert_equal ['group 10', 'group 11'], json['groups'].pluck('marker')
    # Core's fields stay where they are, the extension follows them
    assert_equal %w[id name custom_fields marker], json['groups'].first.keys

    xml = render_index 'xml', extension

    assert_equal ['group 10', 'group 11'], xml.xpath('/groups/group/marker').map(&:text)
  end

  def test_add_to_a_single_record
    extension = group_extension do
      define_method :add do |api, group|
        api.marker group.lastname
      end
    end
    group = @groups.first
    json = render_api('json', extension, SHOW, group:) do |api|
      api.group do
        api.id group.id
      end
    end

    assert_equal group.lastname, json['group']['marker']
  end

  def test_add_nested_elements
    extension = group_extension do
      define_method :add do |api, group|
        api.array :tags do
          api.tag id: group.id, name: 'Tag'
        end
      end
    end

    assert_equal [{ 'id' => 10, 'name' => 'Tag' }], render_index('json', extension)['groups'].first['tags']
    assert_equal ['10'], render_index('xml', extension).xpath('/groups/group[1]/tags[@type="array"]/tag/@id').map(&:text)
  end

  def test_visible_decides_per_record
    extension = group_extension do
      define_method(:visible?) { |group| group.id == 11 }

      define_method :add do |api, _group|
        api.marker true
      end
    end

    assert_equal([false, true], render_index('json', extension)['groups'].map { |group| group.key? 'marker' })
  end

  def test_include_applies_with_the_include_parameter_only
    extension = Class.new ApiExtensions::Base do
      node INDEX, 'groups/group', records: :@groups, include: 'markers'

      define_method :add do |api, _group|
        api.marker true
      end
    end

    assert_not render_index('json', extension)['groups'].first.key?('marker')
    assert render_index('json', extension, params: { include: 'users,markers' })['groups'].first['marker']
  end

  def test_preload_runs_once_with_all_records
    extension = group_extension do
      define_method :preload do |records|
        @names = records.to_h { |group| [group.id, "#{group.lastname} (#{records.size})"] }
      end

      define_method :add do |api, group|
        api.marker @names.fetch(group.id)
      end
    end

    assert_equal ['A Team (2)', 'B Team (2)'], render_index('json', extension)['groups'].pluck('marker')
  end

  def test_preload_gets_the_visible_records_only
    extension = group_extension do
      define_method(:visible?) { |group| group.id == 11 }

      define_method :preload do |records|
        @preloaded = records.map(&:id)
      end

      define_method :add do |api, _group|
        api.preloaded @preloaded
      end
    end

    assert_equal([[11]], render_index('json', extension)['groups'].filter_map { |group| group['preloaded'] })
  end

  def test_record_of_an_element_with_its_id_as_attribute
    extension = group_extension do
      define_method :add do |api, group|
        api.marker group.lastname
      end
    end
    json = render_api 'json', extension, INDEX, groups: @groups do |api|
      api.array :groups do
        @groups.each do |group|
          # As core writes journals, changesets or details
          api.group id: group.id do
            api.name group.lastname
          end
        end
      end
    end

    assert_equal ['A Team', 'B Team'], json['groups'].pluck('marker')
  end

  def test_extension_knows_its_template
    extension = group_extension do
      define_method :add do |api, _group|
        api.template template
      end
    end

    assert_equal [INDEX, INDEX], render_index('json', extension)['groups'].pluck('template')
  end

  def test_elements_written_by_send_keep_their_name
    extension = group_extension do
      define_method(:add) { |api, _group| api.marker true }
    end
    # Element names a template may write by __send__ (e.g. from a class name)
    json = render_api 'json', extension, INDEX, groups: @groups do |api|
      api.array :groups do
        api.group do
          api.id @groups.first.id
          %i[write nest active preload adding].each { |name| api.__send__ name, name.to_s }
        end
      end
    end

    assert_equal %w[write nest active preload adding], json['groups'].first.values_at('write', 'nest', 'active', 'preload', 'adding')
  end

  def test_replace_writes_a_key_of_core
    extension = Class.new ApiExtensions::Base do
      node INDEX, 'groups/group', records: :@groups, replace: :name

      define_method(:visible?) { |group| group.id == 10 }

      define_method :replace do |api, _key, group|
        api.name "Renamed #{group.id}"
      end
    end

    # Without the extension (invisible) core writes its value
    assert_equal ['Renamed 10', 'B Team'], render_index('json', extension)['groups'].pluck('name')
    assert_equal ['Renamed 10', 'B Team'], render_index('xml', extension).xpath('/groups/group/name').map(&:text)
  end

  def test_key_written_by_the_template_is_not_added_again
    extension = group_extension do
      define_method :add do |api, group|
        api.name 'Twice'
        api.array :custom_fields do
          api.custom_field id: group.id
        end
        api.marker true
      end
    end
    xml = render_index 'xml', extension

    assert_equal %w[id name custom_fields marker], xml.xpath('/groups/group[1]/*').map(&:name)
    assert_equal ['A Team'], xml.xpath('/groups/group[1]/name').map(&:text)
    assert_equal ['true'], xml.xpath('/groups/group[1]/marker').map(&:text)
  end

  def test_extension_writes_elements_of_the_same_name_in_a_row
    extension = group_extension do
      define_method :add do |api, _group|
        [1, 2].each { |id| api.entry(id:) { api.note "Entry #{id}" } }
      end
    end

    assert_equal ['Entry 1', 'Entry 2'], render_index('xml', extension).xpath('/groups/group[1]/entry/note').map(&:text)
  end

  def test_several_extensions_on_one_node
    first = group_extension do
      define_method :add do |api, _group|
        api.first true
      end
    end
    second = group_extension do
      define_method :add do |api, _group|
        api.second true
      end
    end
    group = render_index('json', first, second)['groups'].first

    assert group['first']
    assert group['second']
  end

  def test_record_missing_from_the_list_is_skipped
    extension = group_extension do
      define_method :add do |api, _group|
        api.marker true
      end
    end
    json = render_api 'json', extension, INDEX, groups: [@groups.first] do |api|
      GROUPS_INDEX.call api, @groups
    end

    assert_equal([true, false], json['groups'].map { |group| group.key? 'marker' })
  end

  def test_template_key_of_a_template_without_virtual_path
    template = ActionView::Template.new 'api.id 1', '/srv/redmine/plugins/foo/app/views/issues/index.api.rsb',
                                        ActionView::Template.registered_template_handler(:rsb), locals: []

    assert_equal 'issues/index', ApiExtensions.template_key(template)
  end

  def test_compiled_template_hands_its_builder_to_the_extensions
    template = ActionView::Template.new 'api.id 1', 'groups/index.api.rsb',
                                        ActionView::Template.registered_template_handler(:rsb),
                                        virtual_path: 'groups/index', locals: []
    code = Redmine::Views::ApiTemplateHandler.call template, template.source

    assert_includes code, 'api = ApiExtensions.wrap(api, self, "groups/index");'
  end

  private

  def group_extension(&)
    Class.new ApiExtensions::Base do
      node INDEX, 'groups/group', records: :@groups
      node SHOW, 'group', record: :@group
      class_eval(&)
    end
  end

  def render_index(format, *extensions, params: {})
    render_api format, *extensions, INDEX, params:, groups: @groups do |api|
      GROUPS_INDEX.call api, @groups
    end
  end

  # Runs the template block as the template would, with the proxy if the
  # extensions want the template; returns the answer parsed
  def render_api(format, *extensions, template, params: {}, **variables)
    controller = ApplicationController.new
    controller.request = ActionDispatch::TestRequest.create
    controller.params = params
    view = controller.view_context
    variables.each { |name, value| view.instance_variable_set :"@#{name}", value }
    builder = Redmine::Views::Builders.for format, controller.request, ActionDispatch::TestResponse.create

    output = ApiExtensions.with_extensions(*extensions) do
      api = ApiExtensions.wrap builder, view, template
      yield api
      api.output
    end
    format == 'json' ? JSON.parse(output) : Nokogiri::XML(output)
  end
end
