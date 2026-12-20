# frozen_string_literal: true

module Additionals
  module Patches
    # Deface picks the overrides of a template by its path only. A template with the same path
    # in another format, such as issues/show.pdf.erb or wiki/show.pdf.erb, got all overrides of
    # the page and logged each of them as an error, as their anchors are not there.
    #
    # Overrides change HTML pages, which is also all the hash check of the overrides looks at.
    # Without a format, as Deface asks for the digest of a template, all of them are kept.
    module DefaceSearchPatch
      def find(details)
        [nil, :html].include?(details[:format]&.to_sym) ? super : []
      end
    end
  end
end
