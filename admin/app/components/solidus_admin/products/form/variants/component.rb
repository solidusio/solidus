# frozen_string_literal: true

class SolidusAdmin::Products::Form::Variants::Component < SolidusAdmin::UI::Pages::Index::Component
  def initialize(product:)
    @product = product
  end

  def embedded? = true

  def model_class = Spree::Variant

  def rows = @product.variants

  def columns
    [
      {
        col: {class: "w-[72px]"},
        header: tag.span("aria-label": Spree::Image.model_name.human, role: "text"),
        data: ->(variant) { component("ui/thumbnail").for(variant) }
      },
      {
        header: :variant,
        data: ->(variant) { variant.options_text }
      },
      {
        header: :price,
        data: ->(variant) {
          tag.div(class: "text-right") do
            safe_join([variant.display_price&.to_html, render(component("products/stock").from_variant(variant))], tag.br)
          end
        }
      }
    ]
  end
end
