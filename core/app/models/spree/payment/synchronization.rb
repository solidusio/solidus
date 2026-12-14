# frozen_string_literal: true

module Spree
  class Payment
    class Synchronization
      def sync(order)
        order.payments.select { |payment| payment.payment_method&.payment_sync_supported? }.each do |payment|
          state = payment.payment_method.gateway_payment_state(payment)&.to_s
          next if state == payment.state

          payment.state_transitions.find { |transition| transition.to == state }&.perform
        end
      end
    end
  end
end
