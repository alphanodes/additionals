# frozen_string_literal: true

module Additionals
  module Patches
    module SettingPatch
      extend ActiveSupport::Concern

      included do
        singleton_class.prepend ClassOverwriteMethods
      end

      module ClassOverwriteMethods
        # Redmine clears its cache of settings in every process once a setting
        # changed, checked once per request (check_cache). The settings of
        # plugins in AdditionalsSetting follow this way without a query of
        # their own.
        def clear_cache
          super
          AdditionalsSetting.clear_cache
        end
      end
    end
  end
end
