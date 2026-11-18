# frozen_string_literal: true

module SolidusAdmin::ControllerHelpers::Locale
  extend ActiveSupport::Concern
  include Spree::Admin::SetsUserLanguageLocaleKey

  included do
    before_action :set_locale
    before_action :update_user_locale
  end

  private

  def update_user_locale
    requested_locale = params[:switch_to_locale] or return

    if requested_locale.to_sym != user_locale
      session[set_user_language_locale_key] = requested_locale

      flash[:notice] = t("spree.locale_changed")
      query = request.query_parameters.except("switch_to_locale").merge("account_menu_open" => true)
      redirect_to "#{request.path}?#{query.to_query}"
    end
  end

  def user_locale
    session[set_user_language_locale_key] || I18n.default_locale
  end

  def set_locale
    I18n.locale = I18n.locale_available?(user_locale) ? user_locale : I18n.default_locale
  end
end
