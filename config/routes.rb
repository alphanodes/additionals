# frozen_string_literal: true

Rails.application.routes.draw do
  resources :issues, only: [] do
    resource 'assign_to_me', only: %i[update], controller: 'additionals_assign_to_me'
    resource 'change_status', only: %i[update], controller: 'additionals_change_status'
  end

  resource :dashboard_async_blocks, only: %i[show create]

  resources :dashboard_blocks, only: %i[index show], constraints: { id: /\w+/ }

  resources :dashboards do
    member do
      post :update_layout_setting
      get :chart_summary
      post :add_block
      post :remove_block
      post :order_blocks
      put :lock
      put :unlock
    end
  end

  resources :projects, only: [] do
    resources :dashboards do
      member do
        post :update_layout_setting
        get :chart_summary
        post :add_block
        post :remove_block
        post :order_blocks
        put :lock
        put :unlock
      end
    end
    resource :dashboard_async_blocks, only: %i[show create]
    resources :dashboard_blocks, only: %i[index show], constraints: { id: /\w+/ }
  end

  resource :global_search, only: [], controller: 'global_search' do
    get :search, on: :collection
    get :semantic, on: :collection
  end

  resource :additionals_macros, only: :show, path: '/help/macros'

  scope 'admin' do
    get 'extended_settings', to: 'additionals_settings#index', as: 'extended_settings'
    get 'extended_settings/:plugin_id/:id', to: 'additionals_settings#show', as: 'extended_setting'
    patch 'extended_settings/:plugin_id/:id', to: 'additionals_settings#update'
  end

  resources :auto_completes, only: [] do
    collection do
      get :issue_assignee
      get :assignee
      get :authors
      get :grouped_principals
      get :grouped_users
      get :custom_field_users
    end
  end
end
