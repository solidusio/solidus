# frozen_string_literal: true

class SolidusAdmin::Products::Form::Variants::Component < SolidusAdmin::UI::Pages::Index::Component
  def initialize(product:)
    @product = product
  end

  def embedded? = true

  def model_class = Spree::Variant

  def rows = @product.variants

  def batch_actions
    [
      {
        label: t(".batch_actions.delete"),
        action: solidus_admin.product_variants_path(@product),
        method: :delete,
        icon: "delete-bin-7-line",
        require_confirmation: true
      }
    ]
  end

  def columns
    [
      {
        col: {class: "w-[72px]"},
        header: tag.span("aria-label": Spree::Image.model_name.human, role: "text"),
        data: ->(variant) {
          thumbnail = begin
            render(component("ui/thumbnail").for(variant))
          rescue
            render(component("ui/thumbnail").for(:variant_fallback))
          end
          next thumbnail if variant.images.any?

          link_to thumbnail, solidus_admin.new_product_image_path(@product, variant_id: variant.id),
            "aria-label": t(".add_image"),
            class: "block",
            data: {turbo_frame: :new_product_image}
        }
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
