# frozen_string_literal: true

module Additionals
  # Jobs do not pass the check of the settings cache a request does: without it
  # a worker keeps the settings changed since it started (also those of
  # AdditionalsSetting). ActiveJob::Base is not reloaded with the code, so the
  # check is added once per process, recognized by the name of this module.
  module JobSettingsCheck
    extend ActiveSupport::Concern

    included do
      before_perform { Setting.check_cache }
    end

    def self.apply!
      ActiveSupport.on_load :active_job do
        include JobSettingsCheck unless ancestors.any? { |mod| mod.name == JobSettingsCheck.name }
      end
    end
  end
end
