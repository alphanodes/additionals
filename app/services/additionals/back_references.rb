# frozen_string_literal: true

module Additionals
  # Where a record is used as the value of custom fields, e.g. the issues that name
  # a contact in a field of theirs. A field takes part once its option is set.
  #
  # Entries are counted with the query class of their list, so the number is always
  # the one the linked list shows, with the same visibility of entries and fields.
  # The list can only be linked if the field is a filter, otherwise the number stands alone.
  # Closed or invalid entries count too: they still belong to the record.
  class BackReferences
    # query:          class name of the query of the list
    # url:            route helper of the list, as _url: mails have no _path helpers
    # project_module: nothing is shown while this module is disabled for all projects
    # list_allowed:   whether the current user may open the list over all projects
    Source = Data.define :query, :url, :project_module, :list_allowed

    # url is nil if the user may not open the list or the field is no filter
    Reference = Data.define :label, :count, :url, :list_params

    class << self
      # Registers the entities of a plugin as source, called in its setup
      def register(class_name, query:, url:, project_module:, list_allowed: -> { true })
        sources[class_name.to_s] = Source.new(query:, url:, project_module:, list_allowed:)
      end

      def sources
        @sources ||= { 'Issue' => Source.new(query: 'IssueQuery', url: :issues_url, project_module: :issue_tracking,
                                             list_allowed: -> { true }) }
      end

      # Whether the option is offered for the field
      def supported?(custom_field)
        supported_format?(custom_field.format) && sources.key?(custom_field.class.customized_class&.name)
      end

      def for(record)
        return [] if record.new_record?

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

        fields = CustomField.visible
                            .where(type: active_field_types, field_format: formats.map(&:name))
                            .sorted
                            .select { |field| field.show_back_references? && supported?(field) }
        fields_in_use fields, record
      end

      # Limits the query to known classes too: a field left behind by a removed
      # plugin has none anymore and could not be loaded
      def active_field_types
        active = sources.select { |_name, source| Redmine::AccessControl.active_module? source.project_module }
        active.keys.map { |name| "#{name}CustomField" }
      end

      # Building a query with all its filters is expensive, most fields do not need it
      def fields_in_use(fields, record)
        return [] if fields.empty?

        used_ids = CustomValue.where(custom_field_id: fields.map(&:id), value: record.id.to_s)
                              .distinct
                              .pluck(:custom_field_id)
        fields.select { |field| used_ids.include? field.id }
      end

      def reference_for(field, record)
        source = sources[field.class.customized_class.name]
        query = query_for source, field, record
        return unless query

        # a scope may join, e.g. a contact comes once for each of its projects
        count = query.base_scope.distinct.count :id
        return if count.zero?

        Reference.new label: field.back_references_label.presence || field.name,
                      count:,
                      url: (source.url if field.is_filter? && source.list_allowed.call),
                      list_params: query.as_params
      end

      # nil if the user may not filter by the field: the query drops such a filter
      # and would count all entries
      def query_for(source, field, record)
        filter = "cf_#{field.id}"
        query = source.query.constantize.new name: '_', filters: {}
        offer_filter query, field unless field.is_filter?
        query.add_filter filter, '=', [record.id.to_s]
        query if query.has_filter? filter
      end

      # Lets this one query filter by a field that lists do not offer as filter. The
      # own filters have to be there first, the query would not add them anymore.
      def offer_filter(query, field)
        query.available_filters
        query.send :add_custom_field_filter, field
      end
    end
  end
end
