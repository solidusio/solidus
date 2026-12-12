# frozen_string_literal: true

class SolidusAdmin::Orders::Show::Shipments::Shipment::Component < SolidusAdmin::UI::Pages::Index::Component
  def initialize(shipment:, index:)
    @shipment = shipment
    @index = index
  end

  def model_class
    Spree::LineItem
  end

  def rows
    @shipment.manifest
  end

  def columns
    [
      {
        header: t(".product"),
        data: ->(item) {
          variant = item.variant
          render component("ui/resource_item").new(
            thumbnail: (variant.images.first || variant.product.gallery.images.first)&.url(:small),
            title: variant.name,
            subtitle: "#{variant.sku}#{variant.options_text.presence&.prepend(" - ")}"
          )
        }
      },
      {
        header: t(".quantity"),
        col: {class: "w-24"},
        data: ->(item) { item.quantity.to_s }
      },
      {
        header: t(".total_price"),
        col: {class: "w-28"},
        data: ->(item) {
          line_item = item.line_item
          Spree::Money.new(line_item.price * item.quantity, currency: line_item.currency).to_html
        }
      }
    ]
  end

  def shipping_method_description
    return unless @shipment.shipping_method

    "#{@shipment.shipping_method.name} - #{@shipment.display_cost}"
  end
end
