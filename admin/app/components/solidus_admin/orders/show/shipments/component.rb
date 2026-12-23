# frozen_string_literal: true

class SolidusAdmin::Orders::Show::Shipments::Component < SolidusAdmin::BaseComponent
  def initialize(order:)
    @order = order
  end
end
