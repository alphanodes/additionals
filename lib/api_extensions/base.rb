# frozen_string_literal: true

module ApiExtensions
  # An extension of API answers. A subclass names the templates and the nodes
  # in them it extends, and writes its fields with the builder of the template:
  #
  #   class MyPluginGroup < Base
  #     node 'groups/show',  'group',        record:  :@group
  #     node 'groups/index', 'groups/group', records: :@groups
  #
  #     def visible?(group) = User.current.admin? && !group.builtin?
  #
  #     def add(api, group)
  #       api.my_value group.my_value
  #     end
  #   end
  #
  # A node is the path of element names from the root of the answer. Its
  # record comes from an instance variable of the view: record: names the
  # record itself, records: a list, in which the record is found by the id the
  # template wrote for the element (templates write it first).
  #
  # One instance serves one answer, so preload may keep what it loaded; template
  # tells which answer, for fields of the single record only:
  #
  #   api.history issue.history if template == 'issues/show'
  #
  # Extensions are not subclassed (a subclass has no nodes of its parent):
  # extensions with code in common share it in a module.
  class Base
    extend RedminePluginKit::Extensions::Abstract

    abstract!

    Node = Struct.new :template, :path, :record, :records, :include, :replace, keyword_init: true

    class << self
      def nodes
        @nodes ||= []
      end

      # include: only with ?include=<name>, as core does with attachments.
      # replace: keys of the node core writes, which replace writes instead.
      def node(template, path, record: nil, records: nil, include: nil, replace: [])
        source = record || records
        raise ArgumentError, "#{name}: either record: or records:" if record && records
        raise ArgumentError, "#{name}: record: or records: names an instance variable (:@issue)" unless source.to_s.start_with? '@'

        nodes << Node.new(template: template.to_s,
                          path: path.to_s,
                          record: record&.to_sym,
                          records: records&.to_sym,
                          include: include&.to_s,
                          replace: Array(replace).map(&:to_s))
      end
    end

    attr_reader :view, :template

    def initialize(view, template)
      @view = view
      @template = template
    end

    # Once per answer before the first record, with all records of the node the
    # extension shows (visible?): loads what add needs, so a list costs no query
    # per record
    def preload(records); end

    def visible?(_record)
      true
    end

    def add(api, record); end

    # Writes key in place of core, for a key named by replace: of the node
    def replace(_api, key, _record)
      raise NotImplementedError, "#{self.class.name} replaces #{key} without a replace method"
    end
  end
end
