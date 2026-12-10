# frozen_string_literal: true

class SolidusAdmin::Orders::Show::Summary::Component < SolidusAdmin::BaseComponent
  ADJUSTABLE_TYPES = %w[Spree::LineItem Spree::Shipment Spree::Order].freeze

  def initialize(order:)
    @order = order
  end

  def adjustment_items
    @order.all_adjustments.additional
      .select { helpers.can?(:show, _1) }
      .group_by(&:adjustable_type)
      .sort_by { |type, _| ADJUSTABLE_TYPES.index(type) || ADJUSTABLE_TYPES.size }
      .map do |type, adjustments|
        {
          label: t(".adjustable.#{type.demodulize.underscore}"),
          value: Spree::Money.new(adjustments.sum(&:amount), currency: @order.currency),
          items: adjustments.map { |adj| {label: adj.label, value: adj.display_amount} }
        }
      end
  end
end
