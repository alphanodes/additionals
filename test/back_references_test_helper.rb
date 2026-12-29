# frozen_string_literal: true

module Additionals
  module BackReferencesTestHelper
    # Treats a core format like that of a plugin whose record page shows back references
    def with_back_references_for(format_name)
      format = Redmine::FieldFormat.find format_name
      format.define_singleton_method(:back_references_supported?) { true }
      yield
    ensure
      format.singleton_class.remove_method :back_references_supported?
    end
  end
end
