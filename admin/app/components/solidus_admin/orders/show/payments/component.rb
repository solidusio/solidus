# frozen_string_literal: true

class SolidusAdmin::Orders::Show::Payments::Component < SolidusAdmin::UI::Pages::Index::Component
  def initialize(order:)
    @order = order
  end

  def model_class
    Spree::Payment
  end

  def rows
    @order.payments
  end

  def embedded?
    true
  end

  def title
    return t(".title") unless @order.payment_state?

    safe_join([
      t(".title"),
      render(component("ui/badge").new(
        name: t("spree.payment_states.#{@order.payment_state}"),
        color: @order.paid? ? :green : :yellow,
        size: :s
      ))
    ], " ")
  end

  def columns
    [
      {
        header: t(".identifier"),
        data: ->(payment) {
          tag.div(class: "flex flex-col gap-1 py-2") do
            tag.div(class: "flex items-center gap-1.5") do
              tag.span(payment.number) + render(component("ui/badge").new(
                name: t("spree.payment_states.#{payment.state}"),
                color: state_color(payment),
                size: :s
              ))
            end + tag.span(l(payment.updated_at, format: :short), class: "text-xs text-gray-500")
          end
        }
      },
      {
        header: t(".method"),
        data: ->(payment) { payment.payment_method.name }
      },
      {
        header: t(".transaction_id"),
        data: :transaction_id
      },
      {
        header: t(".amount"),
        col: {class: "w-28"},
        data: ->(payment) { tag.span(payment.display_amount.to_html, class: "font-semibold") }
      }
    ]
  end

  def sync_payment_method_names
    @order.payments.filter_map(&:payment_method).select(&:payment_sync_supported?).map(&:name).uniq.to_sentence
  end

  private

  def state_color(payment)
    case payment.state
    when "completed" then :green
    when "failed", "invalid" then :red
    when "void" then :graphite_light
    else :yellow
    end
  end
end
