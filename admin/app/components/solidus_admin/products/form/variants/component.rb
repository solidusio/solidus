# frozen_string_literal: true

class SolidusAdmin::Products::Form::Variants::Component < SolidusAdmin::UI::Pages::Index::Component
  def initialize(product:)
    @product = product
  end

  def embedded? = true

  def model_class = Spree::Variant

  def search_url = (solidus_admin.product_path(@product) if @product.variants.any?)

  def search_turbo_frame = dom_id(@product, :variants)

  def search_placeholder = t(".search_placeholder")

  def search_key = :sku_or_option_values_name_or_option_values_presentation_cont

  def filters
    [
      {
        label: chosen_stock_location_ids.any? ? t(".locations", count: chosen_stock_location_ids.size) : t(".all_locations"),
        combinator: "or",
        attribute: "stock_items_stock_location_id",
        predicate: "in",
        options: Spree::StockLocation.pluck(:name, :id)
      },
      *@product.option_types.includes(:option_values).map do |option_type|
        {
          label: option_type.presentation,
          combinator: "or",
          attribute: "option_values_id",
          predicate: "in",
          options: option_type.option_values.map { [_1.presentation, _1.id] }
        }
      end
    ]
  end

  def row_url(variant)
    solidus_admin.edit_product_variant_path(@product, variant, q: search_params&.to_unsafe_h, _turbo_frame: :product_variant_form)
  end

  def rows = @product.variants.ransack(search_params).result(distinct: true)

  def table_summary = t(".showing", count: rows.size)

  def batch_actions
    [
      {
        label: t(".batch_actions.delete"),
        action: solidus_admin.product_variants_path(@product, q: search_params&.to_unsafe_h),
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
            on_hand = t(".infinity") unless variant.should_track_inventory?
            safe_join(
              [
                tag.span(variant.display_price&.to_html),
                tag.span(t(".available", on_hand:, count: locations), class: "text-xs")
              ]
            )
          end
        }
      }
    ]
  end

  def chosen_stock_location_ids
    conditions = search_params
      &.dig(:g)
      &.values
      &.flat_map { _1[:c]&.values || [] } || []

    conditions
      .select { _1[:a]&.include?("stock_items_stock_location_id") }
      .flat_map { _1[:v] }.map(&:to_i)
  end

  def stock_by_variant
    @stock_by_variant ||= begin
      stock_items = Spree::StockItem
        .joins(:stock_location)
        .merge(Spree::StockLocation.active)
        .where(variant_id: rows.map(&:id))
      stock_items = stock_items.where(stock_location_id: chosen_stock_location_ids) if chosen_stock_location_ids.any?

      stock_items
        .group(:variant_id)
        .pluck(:variant_id, Arel.sql("SUM(count_on_hand)"), Arel.sql("COUNT(*)"))
        .to_h { |variant_id, on_hand, locations| [variant_id, [on_hand, locations]] }
    end
  end
end
