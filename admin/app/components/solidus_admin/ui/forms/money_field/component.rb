# frozen_string_literal: true

class SolidusAdmin::UI::Forms::MoneyField::Component < SolidusAdmin::BaseComponent
  def initialize(form:, method:, currency: nil, currency_method: nil, currencies: nil, hint: nil, tip: nil, **attributes)
    @form = form
    @method = method
    @currency_method = currency_method
    @currency = (currency_method ? form.object.public_send(currency_method) : currency) || Spree::Config.currency
    @currencies = currencies
    @hint = hint
    @tip = tip
    @attributes = attributes
  end

  def label = @form.object.class.human_attribute_name(@method)

  def input_id = "#{stimulus_id}_#{@form.object_name}_#{@method}"

  def errors = @form.object.errors.messages_for(@method).presence

  def amount
    value = @form.object.public_send(@method)
    return if value.blank?

    # We hard-code the locale for rendering the input money contents because
    # other locales (i.e. +:fr+) are rejected as invalid number values in HTML.
    locale = :en
    precision = ::Money::Currency.wrap(@currency).exponent

    number_with_precision(value, precision:, locale:)
  end

  def symbol_for(currency) = ::Money::Currency.wrap(currency).symbol.presence || currency

  def currency_choices
    ((@currencies || Spree::Config.available_currencies.map(&:iso_code)) | [@currency]).compact
  end
end
