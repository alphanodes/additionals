# frozen_string_literal: true

module Additionals
  module Patches
    module TimeEntryQueryPatch
      extend ActiveSupport::Concern

      included do
        prepend InstanceOverwriteMethods
      end

      module InstanceOverwriteMethods
        # A list checks permissions per project of its time entries, which reads
        # the enabled modules: loaded for all projects of the list at once
        def results_scope(...)
          super.preload project: :enabled_modules
        end
      end
    end
  end
end
