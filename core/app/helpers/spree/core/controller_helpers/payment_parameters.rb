# frozen_string_literal: true

module Spree
  module Core::ControllerHelpers::PaymentParameters
    # This method handles the awkwardness of how the html forms are currently
    # set up for frontend.
    #
    # This method expects a params hash in the format of:
    #
    #  {
    #    payment_source: {
    #      # The keys here are spree_payment_method.id's
    #      '1' => {...source attributes for payment method 1...},
    #      '2' => {...source attributes for payment method 2...},
    #    },
    #    order: {
    #      # Note that only a single entry is expected/handled in this array
    #      payments_attributes: [
    #        {
    #          payment_method_id: '1',
    #        },
    #      ],
    #      ...other params...
    #    },
    #    ...other params...
    #  }
    #
    # And this method modifies the params into the format of:
    #
    #  {
    #    order: {
    #      payments_attributes: [
    #        {
    #          payment_method_id: '1',
    #          source_attributes: {...source attributes for payment method 1...}
    #        },
    #      ],
    #      ...other params...
    #    },
    #    ...other params...
    #  }
    #
    def move_payment_source_into_payments_attributes(params)
      # Step 1: Gather all the information and ensure all the pieces are there.

      return params if params[:payment_source].blank?

      payment_params = params[:order] &&
        params[:order][:payments_attributes]&.first
      return params if payment_params.blank?

      payment_method_id = payment_params[:payment_method_id]
      return params if payment_method_id.blank?

      source_params = params[:payment_source][payment_method_id]
      return params if source_params.blank?

      # Step 2: Perform the modifications.

      payment_params[:source_attributes] = source_params
      params.delete(:payment_source)

      params
    end

    # This method handles the awkwardness of how the html forms are currently
    # set up for frontend.
    #
    # This method expects a params hash in the format of:
    #
    #  {
    #    order: {
    #      wallet_payment_source_id: '123',
    #      ...other params...
    #    },
    #    cvc_confirm: '456', # optional
    #    ...other params...
    #  }
    #
    # And this method modifies the params into the format of:
    #
    #  {
    #    order: {
    #      payments_attributes: [
    #        {
    #          source_attributes: {
    #            wallet_payment_source_id: '123',
    #            verification_value: '456',
    #          },
    #        },
    #      ]
    #      ...other params...
    #    },
    #    ...other params...
    #  }
    #
    def move_wallet_payment_source_id_into_payments_attributes(params)
      return params if params[:order].blank?

      wallet_payment_source_id = params[:order][:wallet_payment_source_id].presence
      cvc_confirm = params[:cvc_confirm].presence

      return params if wallet_payment_source_id.nil?

      params[:order][:payments_attributes] = [
        {
          source_attributes: {
            wallet_payment_source_id:,
            verification_value: cvc_confirm
          }
        }
      ]

      params[:order].delete(:wallet_payment_source_id)
      params.delete(:cvc_confirm)

      params
    end

    # @deprecated This method is deprecated and will be removed in Solidus 5.0.0.
    #
    # This behaviour is no longer needed since the amount is no longer a
    # permitted attribute. Instead, payment amounts are set automatically in an
    # after_create callback for payments with an amount of zero.
    #
    # This is a strange thing to do since an order can have multiple payments
    # but we always assume that it only has a single payment and that its
    # amount should be the current order total after store credit is applied.
    # We should reconsider this method and its usage at some point.
    #
    # This method expects a params hash in the format of:
    #
    #  {
    #    order: {
    #      # Note that only a single entry is expected/handled in this array
    #      payments_attributes: [
    #        {
    #          ...params...
    #        },
    #      ],
    #      ...other params...
    #    },
    #    ...other params...
    #  }
    #
    # And this method modifies the params into the format of:
    #
    #  {
    #    order: {
    #      payments_attributes: [
    #        {
    #          ...params...
    #          amount: <the order total after store credit>,
    #        },
    #      ],
    #      ...other params...
    #    },
    #    ...other params...
    #  }
    #
    def set_payment_parameters_amount(params, order)
      return params if params[:order].blank?
      return params if params[:order][:payments_attributes].blank?

      params[:order][:payments_attributes].first[:amount] = order.order_total_after_store_credit

      params
    end
    deprecate set_payment_parameters_amount: <<~MSG.squish, deprecator: Spree.deprecator
      Remove this call from your controllers. Payment amounts are no longer
      permitted parameters, so the amount it sets is ignored. New checkout
      payments are now set to the order's remaining balance automatically (see
      `Spree::Config.balance_checkout_payment_on_create`).
    MSG

    # This method merges the payment IDs of unprocessed payments into the params
    # hash so that we can re-use existing payment records instead of creating
    # new ones each time a customer navigates through the payment step.
    #
    # It should be run after the wallet payment source ID has been moved into
    # the payments attributes so that it isn't overwritten by that method.
    def merge_payment_parameters_ids(params, order)
      return params if params[:order].blank?
      return params if params[:order][:payments_attributes].blank?

      order.unprocessed_payments.each do |payment|
        payment_params = params[:order][:payments_attributes].find do |p|
          if p[:payment_method_id]
            p[:payment_method_id].to_i == payment.payment_method_id
          elsif p[:source_attributes] && p[:source_attributes][:wallet_payment_source_id]
            wallet_payment_source_id = p[:source_attributes][:wallet_payment_source_id]
            wallet_payment_source = order.user&.wallet&.find(wallet_payment_source_id)
            wallet_payment_source&.payment_source&.payment_method_id == payment.payment_method_id
          end
        end
        payment_params[:id] = payment.id if payment_params
      end

      params
    end
  end
end
