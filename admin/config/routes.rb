# frozen_string_literal: true

SolidusAdmin::Engine.routes.draw do
  require "solidus_admin/admin_resources"
  extend SolidusAdmin::AdminResources

  resource :account, only: :show
  resources :countries, only: [], defaults: {format: :json} do
    get "states", to: "countries#states"
  end

  resource :taxons, only: [] do
    get :pretty_names
  end

  resources :states, only: [:index], defaults: {format: :json}

  admin_resources :products, only: [:index, :update, :destroy] do
    collection do
      put :discontinue
      put :activate
    end

    resources :images, controller: :product_images do
      collection do
        delete :destroy
      end

      member do
        patch :move
      end
    end
    resources :taxons, only: [:new, :create], controller: :product_taxons
    resources :variants, only: [:new, :create, :edit, :update], controller: :product_variants do
      collection do
        delete :destroy
      end
    end
  end

  admin_resources :products, only: [
    :new, :create, :show, :edit
  ], constraints: -> { SolidusAdmin::Config.enable_alpha_features? }

  admin_resources :orders, only: [:index]

  admin_resources :orders, except: [
    :destroy, :index
  ], constraints: -> { SolidusAdmin::Config.enable_alpha_features? } do
    resources :adjustments, only: [:index] do
      collection do
        delete :destroy
        put :lock
        put :unlock
      end
    end

    resources :line_items, only: [:destroy, :create, :update]
    resource :customer
    resource :ship_address, only: [:show, :edit, :update], controller: "addresses", type: "ship"
    resource :bill_address, only: [:show, :edit, :update], controller: "addresses", type: "bill"

    member do
      get :variants_for
      get :customers_for
    end
  end

  admin_resources :payment_methods,
    constraints: -> { SolidusAdmin::Config.enable_alpha_features? },
    except: [:show],
    sortable: true

  admin_resources :users do
    member do
      get :addresses
      put :update_addresses
      get :orders
      get :items
    end

    resources :store_credits, only: [:index, :show, :new, :create], controller: "store_credits" do
      member do
        get :edit_amount
        put :update_amount
        get :edit_memo
        put :update_memo
        get :edit_validity
        put :invalidate
      end
    end
  end

  admin_resources :promotions, only: [:index, :destroy]
  admin_resources :properties, except: [:show]
  admin_resources :option_types, except: [:show], sortable: true do
    admin_resources :option_values, only: [:new, :create, :destroy], controller: "option_values", sortable: false
  end
  admin_resources :option_values, only: [:edit, :update], sortable: true
  admin_resources :taxonomies, only: [:index, :destroy], sortable: true
  admin_resources :promotion_categories, only: [:index, :destroy]
  admin_resources :tax_categories, except: [:show]
  admin_resources :tax_rates, except: [:show]
  admin_resources :stock_items, only: [:index, :edit, :update]
  admin_resources :shipping_methods, only: [:index, :destroy]
  admin_resources :shipping_categories, except: [:show]
  admin_resources :stock_locations, except: [:show] do
    resources :stock_movements, only: [:index]
  end
  admin_resources :stores, except: [:show]
  admin_resources :zones, except: [:show]
  admin_resources :refund_reasons, except: [:show]
  admin_resources :reimbursement_types, only: [:index]
  admin_resources :return_reasons, except: [:show]
  admin_resources :roles, except: [:show]
  admin_resources :adjustment_reasons, except: [:show]
  admin_resources :store_credit_reasons, except: [:show]
  admin_resources :product_option_types, only: [], sortable: true
end
