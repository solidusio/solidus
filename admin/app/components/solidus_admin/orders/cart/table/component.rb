# frozen_string_literal: true

class SolidusAdmin::Orders::Cart::Table::Component < SolidusAdmin::UI::ResourceTable::Component
  def model_class = Spree::LineItem

  def embedded? = true

  def columns
    [
      {
        header: :product,
        data: ->(line_item) do
          variant = line_item.variant
          image = variant.images.first || variant.product.gallery.images.first

          component("ui/resource_item").new(
            thumbnail: image&.url(:small),
            title: variant.name,
            subtitle: "#{variant.sku}#{variant.options_text.presence&.prepend("- ")}"
          )
        end
      },
      {
        header: :quantity,
        col: {class: "w-28"},
        data: ->(line_item) do
          solidus_form_for(line_item, url: line_item_path(line_item), html: {
            "data-controller": "readonly-when-submitting"
          }) do |f|
            f.input(
              :quantity,
              type: :number,
              "aria-label": Spree::LineItem.human_attribute_name(:quantity),
              min: 0,
              class: "!w-16 inline-block",
              "data-action": "input->#{component("orders/cart").stimulus_id}#updateLineItem"
            )
          end
        end
      },
      {
        header: :price,
        col: {class: "w-24"},
        data: ->(line_item) do
          tag.span(line_item.single_money.to_html, class: "text-gray-500 font-normal text-sm")
        end
      },
      {
        header: -> { tag.span(t(".actions"), class: "sr-only") },
        col: {class: "w-20"},
        data: ->(line_item) do
          form_for(line_item, url: line_item_path(line_item), method: :delete) do
            render component("ui/button").new(
              scheme: :ghost,
              size: :s,
              title: t("spree.delete"),
              icon: "close-line",
              "data-turbo-confirm": t("spree.are_you_sure")
            )
          end
        end
      }
    ]
  end

  private

  def line_item_path(line_item)
    solidus_admin.order_line_item_path(line_item.order, line_item)
  end
end
