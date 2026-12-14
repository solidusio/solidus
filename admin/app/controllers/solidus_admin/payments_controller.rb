# frozen_string_literal: true

module SolidusAdmin
  class PaymentsController < SolidusAdmin::BaseController
    def sync
      load_order

      Spree::Config.payment_synchronizer.sync(@order)

      redirect_to order_path(@order), status: :see_other, notice: t(".success", payment_methods: synced_payment_method_names)
    end

    private

    def synced_payment_method_names
      @order.payments.filter_map(&:payment_method).select(&:payment_sync_supported?).map(&:name).uniq.to_sentence
    end

    def load_order
      @order = Spree::Order.find_by!(number: params[:order_id])
      authorize! action_name, @order
    end
  end
end
