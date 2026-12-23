# frozen_string_literal: true

class SolidusAdmin::Products::Show::Variants::Form::Component < SolidusAdmin::BaseComponent
  def initialize(product:, variant:, price: {}, stock_quantities: {}, backorderable: false)
    @product = product
    @variant = variant
    @price = price
    @stock_quantities = stock_quantities
    @backorderable = backorderable
  end

  def form_id = dom_id(@variant, "#{stimulus_id}_form")

  def title = @variant.persisted? ? t(".edit_title") : t(".new_title")

  def form_url
    q = params[:q]&.to_unsafe_h
    if @variant.persisted?
      solidus_admin.product_variant_path(@product, @variant, q:)
    else
      solidus_admin.product_variants_path(@product, q:)
    end
  end

  def option_types = @product.option_types.includes(:option_values)

  def stock_locations = Spree::StockLocation.active.order_default

  def price = Spree::Price.new(amount: @price[:amount])

  def country_options = Spree::Country.order(:name).map { [_1.name, _1.iso] }
end
