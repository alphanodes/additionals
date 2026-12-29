# frozen_string_literal: true

module Additionals
  # Where a record is used as the value of custom fields, e.g. the issues that name
  # a contact in a field of theirs. A field takes part once its option is set.
  #
  # Entries are counted with the query class of their list, so the number is always
  # the one the linked list shows, with the same visibility of entries and fields.
  class BackReferences
    # query:   class name of the query of the list
    # path:    route helper of the list
    # filters: filters in addition to the custom field, { name => [operator, values] }
    Source = Data.define :query, :path, :filters

    Reference = Data.define :label, :count, :path, :list_params

    class << self
      # Registers the entities of a plugin as source, called in its setup
      def register(class_name, query:, path:, filters: {})
        sources[class_name.to_s] = Source.new(query:, path:, filters:)
      end

      def sources
        @sources ||= { 'Issue' => Source.new(query: 'IssueQuery',
                                             path: :issues_path,
                                             filters: { 'status_id' => ['*', ['']] }) }
      end

      # Whether the option is offered for the field
      def supported?(custom_field)
        supported_format?(custom_field.format) && sources.key?(custom_field.class.customized_class&.name)
      end

      def for(record)
        fields_for(record).filter_map { |field| reference_for field, record }
      end

      private

      def supported_format?(format)
        format.respond_to?(:back_references_supported?) && format.back_references_supported?
      end

      def fields_for(record)
        formats = Redmine::FieldFormat.all.values.select do |format|
          supported_format?(format) && format.target_class.name == record.class.name
        end

        CustomField.where(field_format: formats.map(&:name), is_filter: true)
                   .sorted
                   .select { |field| field.show_back_references? && supported?(field) }
      end

      def reference_for(field, record)
        source = sources[field.class.customized_class.name]
        query = query_for source, "cf_#{field.id}", record
        return unless query

        count = query.base_scope.count
        return if count.zero?

        Reference.new label: field.back_references_label.presence || field.name,
                      count:,
                      path: source.path,
                      list_params: query.as_params
      end

      # nil if the user may not filter by the field: the query drops such a filter
      # and would count all entries
      def query_for(source, filter, record)
        query = source.query.constantize.new name: '_', filters: {}
        source.filters.each { |name, (operator, values)| query.add_filter name, operator, values }
        query.add_filter filter, '=', [record.id.to_s]
        query if query.has_filter? filter
      end
    end
  end
end
