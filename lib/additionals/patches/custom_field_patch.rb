# frozen_string_literal: true

module Additionals
  module Patches
    module CustomFieldPatch
      extend ActiveSupport::Concern

      included do
        include InstanceMethods

        # See Additionals::BackReferences
        store_accessor :format_store, :show_back_references, :back_references_label
        safe_attributes 'show_back_references', 'back_references_label',
                        if: ->(custom_field, _user) { Additionals::BackReferences.supported? custom_field }
      end

      module InstanceMethods
        def show_back_references?
          RedminePluginKit.true? show_back_references
        end
      end
    end
  end
end
