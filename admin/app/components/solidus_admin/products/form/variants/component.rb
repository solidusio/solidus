# frozen_string_literal: true

class SolidusAdmin::Products::Form::Variants::Component < SolidusAdmin::UI::Pages::Index::Component
  def initialize(product:)
    @product = product
  end

  def embedded? = true

  def model_class = Spree::Variant

  def search_url = solidus_admin.product_path(@product)

  def search_key = :sku_or_option_values_name_or_option_values_presentation_cont

  def rows = @product.variants.ransack(search_params).result(distinct: true)

  def table_summary = t(".showing", count: rows.size)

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
          tag.div(class: "flex flex-col items-end gap-1") do
            on_hand, locations = stock_by_variant.fetch(variant.id, [0, 0])
            safe_join(
              [
                tag.span(variant.display_price&.to_html),
                tag.span(t(".available", on_hand:, count: locations))
              ]
            )
          end
        }
      }
    ]
  end

  def stock_by_variant
    @stock_by_variant ||= Spree::StockItem
      .joins(:stock_location)
      .merge(Spree::StockLocation.active)
      .where(variant_id: rows.map(&:id))
      .group(:variant_id)
      .pluck(:variant_id, Arel.sql("SUM(count_on_hand)"), Arel.sql("COUNT(*)"))
      .to_h { |variant_id, on_hand, locations| [variant_id, [on_hand, locations]] }
  end
end
