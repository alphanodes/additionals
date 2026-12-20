# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

module ApiTest
  class AdditionalsApiAuthenticatedTest < Additionals::ApiTest
    # Core takes the credentials of the REST API for every format of an action
    # in accept_api_auth, the Atom key only for a feed
    test 'additionals_api_authenticated? names requests signed in with api credentials, whatever their format' do
      user = users :users_002
      cases = { ['/issues/1.json', credentials('jsmith')] => true,
                ['/issues/1', { 'X-Redmine-API-Key' => user.api_key }] => true,
                ['/issues.atom', credentials('jsmith')] => true,
                ["/issues.atom?key=#{user.atom_key}", {}] => false }

      cases.each do |(path, headers), expected|
        get(path, headers:)

        assert_response :success, path
        assert_equal expected, controller.send(:additionals_api_authenticated?, user), path
      end
    end

    # Without .json or .xml core takes the session first, the key of somebody else is ignored
    test 'additionals_api_authenticated? is false for a session and without credentials' do
      log_user 'jsmith', 'jsmith'
      get '/issues/1', headers: { 'X-Redmine-API-Key' => users(:users_001).api_key }

      assert_not controller.send(:additionals_api_authenticated?, users(:users_002))

      reset!
      get '/issues/1'

      assert_not controller.send(:additionals_api_authenticated?, User.anonymous)
    end
  end
end
