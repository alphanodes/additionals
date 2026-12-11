# frozen_string_literal: true

module Additionals
  module Patches
    module PluginPatch
      extend ActiveSupport::Concern

      included do
        prepend InstanceOverwriteMethods
      end

      module InstanceOverwriteMethods
        # A plugin with extended settings registers no settings of Redmine, but
        # is configured on its tiles: the list of plugins offers it a link too.
        # Only once registered: the registration reads the settings partial of
        # a configurable plugin, and a code reload registers all plugins anew
        # on the patched class.
        def configurable?
          super || (self.class.registered_plugins[id].equal?(self) && Additionals::ExtendedSettings.used_by?(id))
        end
      end
    end
  end
end
