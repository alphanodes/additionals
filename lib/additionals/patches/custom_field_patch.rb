# frozen_string_literal: true

module Additionals
  module Patches
    module CustomFieldPatch
      extend ActiveSupport::Concern

      included do
        include InstanceMethods

        # See Additionals::BackReferences
        store_accessor :format_store, :show_back_references, :back_references_label
        # Without a condition on the format: a new field gets its format in the same
        # assignment, the condition would still see none and drop the values
        safe_attributes 'show_back_references', 'back_references_label'
      end

      module InstanceMethods
        def show_back_references?
          RedminePluginKit.true? show_back_references
        end
      end
    end
  end
end
