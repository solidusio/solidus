# frozen_string_literal: true

class SolidusAdmin::ShippingMethods::Form::Component < SolidusAdmin::BaseComponent
  include SolidusAdmin::Layout::PageHelpers

  def initialize(shipping_method:, id:, url:)
    @shipping_method = shipping_method
    @id = id
    @url = url
    @calculators = Rails.application.config.spree.calculators.shipping_methods
  end

  def tax_category_options
    tax_categories = Spree::TaxCategory.all.to_a | [@shipping_method.tax_category].compact
    tax_categories.map { [_1.name, _1.id] }
  end
end
