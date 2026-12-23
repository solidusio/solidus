# frozen_string_literal: true

class SolidusAdmin::Users::Orders::Table::Component < SolidusAdmin::UI::ResourceTable::Component
  def model_class
    Spree::Order
  end

  def row_url(order)
    spree.edit_admin_order_path(order)
  end

  def columns
    [
      {
        header: :order,
        data: ->(order) { content_tag :div, order.number, class: "font-semibold" }
      },
      {
        header: :state,
        data: ->(order) do
          component("ui/badge").new(name: order.state.humanize, color: state_color(order.state))
        end
      },
      {
        header: :date,
        data: ->(order) { content_tag :div, l(order.created_at, format: :short) }
      },
      {
        header: :payment,
        data: ->(order) do
          next unless order.payment_state?

          color = order.paid? ? :green : :yellow
          component("ui/badge").new(name: order.payment_state.humanize, color:)
        end
      },
      {
        header: :shipment,
        data: ->(order) do
          next unless order.shipment_state?

          color = order.shipped? ? :green : :yellow
          component("ui/badge").new(name: order.shipment_state.humanize, color:)
        end
      },
      {
        header: :total,
        data: ->(order) { content_tag :div, order.display_total }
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
end
