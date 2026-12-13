# frozen_string_literal: true

class SolidusAdmin::Users::Items::Table::Component < SolidusAdmin::UI::ResourceTable::Component
  def model_class
    Spree::LineItem
  end

  def row_url(item)
    spree.edit_admin_order_path(item.order)
  end

  def columns
    [
      {
        col: {class: "w-[8%]"},
        header: :date,
        data: ->(item) do
          content_tag :div, l(item.order.created_at, format: :short), class: "text-sm"
        end
      },
      {
        col: {class: "w-[8%]"},
        header: tag.span("aria-label": Spree::Image.model_name.human, role: "text"),
        data: ->(item) do
          image = item.variant.gallery.images.first ||
            item.variant.product.gallery.images.first or next

          render component("ui/thumbnail").new(src: image.url(:small), alt: item.product.name)
        end
      },
      {
        col: {class: "w-[24%]"},
        header: t(".description_column_header"),
        data: ->(item) { item_name_with_variant_and_sku(item) }
      },
      {
        col: {class: "w-[10%]"},
        header: :price,
        data: ->(item) { content_tag :div, item.single_money.to_html }
      },
      {
        col: {class: "w-[7%]"},
        header: :qty,
        data: ->(item) { content_tag :div, item.quantity }
      },
      {
        col: {class: "w-[10%]"},
        header: t(".total_column_header"),
        data: ->(item) { content_tag :div, item.money.to_html }
      },
      {
        col: {class: "w-[15%]"},
        header: :state,
        data: ->(item) do
          state = item.order.state
          component("ui/badge").new(name: state.humanize, color: state_color(state))
        end
      },
      {
        col: {class: "w-[18%]"},
        header: t(".number_column_header"),
        data: ->(item) { content_tag :div, item.order.number, class: "font-semibold text-sm" }
      }
    ]
  end

  private

  def state_color(state)
    case state
    when "complete" then :green
    when "returned" then :red
    when "canceled" then :blue
    when "cart" then :graphite_light
    else :yellow
    end
  end

  def item_name_with_variant_and_sku(item)
    content = []
    content << item.product.name
    content << "(#{item.variant.options_text})" if item.variant.option_values.any?
    if item.variant.sku.present?
      content << safe_join([tag.strong("#{t("spree.sku")}:"), " ", item.variant.sku])
    end

    content_tag(:div, safe_join(content, tag.br), class: "text-sm")
  end
end
