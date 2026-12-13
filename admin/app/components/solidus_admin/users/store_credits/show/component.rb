# frozen_string_literal: true

class SolidusAdmin::Users::StoreCredits::Show::Component < SolidusAdmin::BaseComponent
  include SolidusAdmin::Layout::PageHelpers

  def initialize(user:, store_credit:, events:)
    @user = user
    @store_credit = store_credit
    @events = events
  end

  def model_class
    Spree::StoreCredit
  end

  def form_id
    @form_id ||= "#{stimulus_id}--form-#{@store_credit.id}"
  end

  def edit_validity_url
    solidus_admin.edit_validity_user_store_credit_path(@user, @store_credit, **search_filter_params)
  end

  def edit_memo_url
    solidus_admin.edit_memo_user_store_credit_path(@user, @store_credit, **search_filter_params)
  end

  def edit_amount_url
    solidus_admin.edit_amount_user_store_credit_path(@user, @store_credit, **search_filter_params)
  end
end
