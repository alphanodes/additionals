# frozen_string_literal: true

module Additionals
  module Patches
    module ApiTemplateHandlerPatch
      extend ActiveSupport::Concern

      included do
        singleton_class.prepend ClassOverwriteMethods
      end

      module ClassOverwriteMethods
        # Core compiles an API template to a block with the builder as api
        BUILDER_BLOCK = 'do |api|;'

        # Every API template hands its builder to ApiExtensions.wrap, which
        # returns a proxy if extensions want the template (see ApiExtensions).
        # The code core compiled stays as it is, so another patch of call that
        # changes it keeps working.
        def call(template, source = nil)
          code = super
          return code unless code.include? BUILDER_BLOCK

          key = ApiExtensions.template_key template
          code.sub BUILDER_BLOCK, "#{BUILDER_BLOCK} api = ApiExtensions.wrap(api, self, #{key.to_s.inspect});"
        end
      end
    end
  end
end
