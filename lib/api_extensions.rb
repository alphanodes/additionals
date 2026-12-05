# frozen_string_literal: true

# Fields that plugins add to the REST API answers of Redmine and of other
# plugins, a class each in lib/api_extensions/ of its plugin, see
# RedminePluginKit::Extensions and docs/api-extensions.md.
#
# Core offers no hook in its *.api.rsb templates. Instead of copying a template
# or overriding a helper it calls, the template handler wraps the builder of a
# template with extensions in a Proxy, which adds the fields of the extensions
# while core's template runs unchanged.
module ApiExtensions
  class << self
    # Called in the setup of additionals, at boot and after every code reload
    def load!
      RedminePluginKit::Extensions.load! 'api_extensions'
      @all = RedminePluginKit::Extensions.classes Base
      @index = build_index @all
    end

    # Read at runtime only: the setup of a plugin may run before load!
    def all
      @all || raise('API extensions are read before ApiExtensions.load!')
    end

    # Called by every compiled API template (see ApiTemplateHandlerPatch): the
    # builder itself if no extension wants the template, which is the rule
    def wrap(api, view, template)
      nodes = index[template]
      nodes ? Proxy.new(api, view, nodes, template) : api
    end

    # The builder behind the proxy, for code that asks for its class: a Proxy is
    # a BasicObject, Redmine::Views::Builders::Xml === api does not see through it
    def builder(api)
      Proxy === api ? api.__send__(:proxy_api) : api # rubocop:disable Style/CaseEquality
    end

    # The template as extensions name it (issues/index). A template another
    # plugin hands in as source has no virtual path, its file tells the name.
    def template_key(template)
      template.virtual_path.presence || template.identifier.to_s[%r{/app/views/(.+)\.api\.rsb\z}, 1]
    end

    # For tests: extensions that are no class of a plugin (anonymous ones)
    # apply within the block only
    def with_extensions(*classes)
      previous = @index
      @index = build_index all + classes
      yield
    ensure
      @index = previous
    end

    private

    def index
      @index || raise('API extensions are used before ApiExtensions.load!')
    end

    # template => node path => [[extension class, node], ...]
    def build_index(classes)
      classes.each_with_object({}) do |klass, index|
        klass.nodes.each do |node|
          nodes = index[node.template] ||= {}
          (nodes[node.path] ||= []) << [klass, node]
        end
      end
    end
  end
end
