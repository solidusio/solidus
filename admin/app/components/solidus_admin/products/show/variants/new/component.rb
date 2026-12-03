# frozen_string_literal: true

class SolidusAdmin::Products::Show::Variants::New::Component < SolidusAdmin::BaseComponent
  def initialize(product:, variant:, price: {}, stock_quantities: {}, backorderable: false)
    @product = product
    @variant = variant
    @price = price
    @stock_quantities = stock_quantities
    @backorderable = backorderable
  end

  def form_id = dom_id(@variant, "#{stimulus_id}_form")

  def option_types = @product.option_types.includes(:option_values)

  def stock_locations = Spree::StockLocation.active.order_default

  def price = Spree::Price.new(amount: @price[:amount])

  def country_options = Spree::Country.order(:name).map { [_1.name, _1.iso] }
end
