# frozen_string_literal: true

class SolidusAdmin::Users::StoreCredits::Index::Component < SolidusAdmin::BaseComponent
  include SolidusAdmin::Layout::PageHelpers

  def initialize(user:, store_credits:)
    @user = user
    @store_credits = store_credits
  end

  def new_store_credit_path
    solidus_admin.new_user_store_credit_path(user_id: @user.id)
  end
end
