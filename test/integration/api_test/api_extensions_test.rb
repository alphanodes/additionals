# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

module ApiTest
  class ApiExtensionsTest < Additionals::ApiTest
    MARKER = Class.new ApiExtensions::Base do
      node 'groups/index', 'groups/group', records: :@groups
      node 'groups/show', 'group', record: :@group

      def add(api, group)
        api.marker "group #{group.id}"
      end
    end

    test 'GET /groups adds the fields of an extension in both formats' do
      ApiExtensions.with_extensions MARKER do
        json, xml = api_get_json_and_xml '/groups', headers: credentials('admin')

        assert_equal json['groups'].map { |group| "group #{group['id']}" }, json['groups'].pluck('marker')
        assert_equal xml.xpath('/groups/group/id').map { |id| "group #{id.text}" }, xml.xpath('/groups/group/marker').map(&:text)
      end
    end

    test 'GET /groups/:id adds the fields of an extension' do
      ApiExtensions.with_extensions MARKER do
        get '/groups/10.json', headers: credentials('admin')

        assert_equal 'group 10', response.parsed_body['group']['marker']
      end
    end

    test 'GET /groups answers as core without extension' do
      get '/groups.json', headers: credentials('admin')

      assert_not response.parsed_body['groups'].first.key?('marker')
    end

    test 'GET /groups adds the fields to a template another plugin overrides' do
      Dir.mktmpdir do |dir|
        FileUtils.mkdir_p File.join(dir, 'groups')
        File.write File.join(dir, 'groups', 'index.api.rsb'), <<~RSB
          api.array :groups do
            @groups.each do |group|
              api.group do
                api.id group.id
                api.copied true
              end
            end
          end
        RSB
        paths = GroupsController.view_paths
        GroupsController.prepend_view_path dir

        ApiExtensions.with_extensions MARKER do
          get '/groups.json', headers: credentials('admin')
        end

        group = response.parsed_body['groups'].first

        assert group['copied']
        assert_equal "group #{group['id']}", group['marker']
      ensure
        GroupsController.view_paths = paths
      end
    end
  end
end
