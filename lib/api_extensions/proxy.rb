# frozen_string_literal: true

module ApiExtensions
  # Stands in for the builder of an API template (Redmine::Views::Builders::Json
  # or Xml) and passes every call on. On the way it follows the path of the
  # element being written and the id written for it; before an element with
  # extensions closes, they add their fields to it.
  #
  # Both builders write an element by method_missing and its children in a
  # block, so following the blocks follows the elements, in JSON and in XML
  # alike. A BasicObject, as the builders are: any method name may be an
  # element name. Templates also write elements by __send__, which reaches
  # private methods too, hence their prefix.
  class Proxy < BasicObject
    Frame = ::Struct.new :path, :id, :written

    # nodes: node path => [[extension class, node], ...] of the template
    def initialize(api, view, nodes, template)
      @api = api
      @view = view
      @nodes = nodes
      @template = template
      @frames = [Frame.new('', nil, [])]
      @extensions = {}
      @records = {}
      @visible = {}
    end

    def array(tag, *args, &block)
      proxy_write tag.to_s, :array, [tag, *args], block
    end

    delegate :output, to: :@api

    def method_missing(sym, *args, &block)
      proxy_write sym.to_s, sym, args, block
    end

    def respond_to_missing?(*)
      true
    end

    private

    # See ApiExtensions.builder
    def proxy_api
      @api
    end

    def proxy_write(name, method, args, block)
      frame = @frames.last
      # A key the template (or an extension before) wrote already, not one this
      # extension writes again (elements of the same name in a row)
      return if proxy_adding_to?(frame) && @written_before.include?(name)
      return if proxy_replaced? frame, name

      frame.written << name
      frame.id = args.first if name == 'id' && args.size == 1 && !block
      return @api.__send__(method, *args) unless block

      # Elements with children may carry their id as attribute (api.journal id: 1 do)
      id = args.first[:id] || args.first['id'] if args.first.is_a? ::Hash
      @api.__send__(method, *args) { proxy_nest name, id, block }
    end

    def proxy_nest(name, id, block)
      parent = @frames.last
      frame = Frame.new(parent.path.empty? ? name : "#{parent.path}/#{name}", id, [])
      @frames.push frame
      block.call self
      proxy_extend_node frame
    ensure
      @frames.pop
    end

    def proxy_extend_node(frame)
      @nodes[frame.path]&.each do |klass, node|
        extension, record = proxy_active klass, node, frame
        next unless extension

        proxy_adding frame do
          extension.add self, record
        end
      end
    end

    # Core's key of a node, which an extension writes instead
    def proxy_replaced?(frame, name)
      return false if @replacing.equal?(frame) && @replacing_key == name

      @nodes[frame.path]&.each do |klass, node|
        next unless node.replace.include? name

        extension, record = proxy_active klass, node, frame
        next unless extension

        proxy_replacing frame, name do
          extension.replace self, name, record
        end
        return true
      end
      false
    end

    # The extension with its record, if it applies to the element
    def proxy_active(klass, node, frame)
      return if node.include && !@view.include_in_api_response?(node.include)

      record = proxy_record_of node, frame
      return unless record

      extension = @extensions[klass] ||= klass.new @view, @template
      [extension, record] if proxy_visible_records(extension, node).include? record
    end

    def proxy_record_of(node, frame)
      return @view.instance_variable_get node.record if node.record

      proxy_records_by_id(node.records)[frame.id]
    end

    def proxy_records_by_id(variable)
      @records[variable] ||= ::Kernel.Array(@view.instance_variable_get(variable)).index_by(&:id)
    end

    # The records of the node the extension shows, preloaded once: with the
    # visible ones only, as the permission of the user may cover only some
    def proxy_visible_records(extension, node)
      @visible[[extension, node]] ||= begin
        records = node.record ? [@view.instance_variable_get(node.record)].compact : proxy_records_by_id(node.records).values
        visible = records.select { |record| extension.visible? record }
        extension.preload visible if visible.any?
        ::Set.new visible
      end
    end

    def proxy_adding_to?(frame)
      @adding.equal? frame
    end

    def proxy_adding(frame)
      previous = [@adding, @written_before]
      @adding = frame
      @written_before = frame.written.dup
      yield
    ensure
      @adding, @written_before = previous
    end

    def proxy_replacing(frame, name)
      previous = [@replacing, @replacing_key]
      @replacing = frame
      @replacing_key = name
      yield
    ensure
      @replacing, @replacing_key = previous
    end
  end
end
