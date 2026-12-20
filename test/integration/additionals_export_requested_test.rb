# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class AdditionalsExportRequestedTest < Additionals::IntegrationTest
  # Without an extension Rails negotiates the format from the Accept header:
  # a check of the extension or of the first type alone lets an export through
  test 'additionals_export_requested? takes the extension and the accept header' do
    cases = { ['/issues.csv', nil] => true,
              ['/issues.pdf', nil] => false,
              ['/issues', 'text/html'] => false,
              ['/issues', '*/*'] => false,
              ['/issues', 'image/png, text/csv'] => true,
              # A wildcard names the export formats as well, in doubt it counts as export
              ['/issues', 'text/*'] => true,
              ['/issues.atom', 'text/csv'] => false }

    cases.each do |(path, accept), expected|
      get path, headers: accept ? { 'Accept' => accept } : {}

      assert_equal expected, controller.send(:additionals_export_requested?, %w[csv xlsx]), "#{path} #{accept}"
    end
  end
end
