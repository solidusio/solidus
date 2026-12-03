# frozen_string_literal: true

require 'spec_helper'

module Spree::Api
  describe 'Checkouts', type: :request do
    before(:each) do
      stub_authentication!
      stub_spree_preferences(track_inventory_levels: false)
      country_zone = create(:zone, name: 'CountryZone')
      @state = create(:state)
      @country = @state.country
      country_zone.members.create(zoneable: @country)
      create(:stock_location)

      @shipping_method = create(:shipping_method, zones: [country_zone])
      @payment_method = create(:credit_card_payment_method)
    end

    context "PUT 'update'" do
      let(:order) do
        order = create(:order_with_line_items)
        # Order should be in a pristine state
        # Without doing this, the order may transition from 'cart' straight to 'delivery'
        order.shipments.delete_all
        order
      end

      before(:each) do
        allow_any_instance_of(Spree::Order).to receive_messages(payment_required?: true)
      end

      it "should transition a recently created order from cart to address" do
        expect(order.state).to eq "cart"
        expect(order.email).not_to be_nil
        put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token }
        expect(order.reload.state).to eq "address"
      end

      it "should transition a recently created order from cart to address with order token in header" do
        expect(order.state).to eq "cart"
        expect(order.email).not_to be_nil
        put spree.api_checkout_path(order), headers: { "X-Spree-Order-Token" => order.guest_token }
        expect(order.reload.state).to eq "address"
      end

      it "can take line_items_attributes as a parameter" do
        line_item = order.line_items.first
        put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { line_items_attributes: { 0 => { id: line_item.id, quantity: 1 } } } }
        expect(response.status).to eq(200)
        expect(order.reload.state).to eq "address"
      end

      it "can take line_items as a parameter" do
        line_item = order.line_items.first
        put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { line_items: { 0 => { id: line_item.id, quantity: 1 } } } }
        expect(response.status).to eq(200)
        expect(order.reload.state).to eq "address"
      end

      it "will return an error if the order cannot transition" do
        order.update!(state: 'address', ship_address: nil)
        put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token }
        expect(response.status).to eq(422)
      end

      context "transitioning to delivery" do
        before do
          order.update_column(:state, "address")
        end

        let(:address) do
          {
            name:  'John Doe',
            address1:   '7735 Old Georgetown Road',
            city:       'Bethesda',
            phone:      '3014445002',
            zipcode:    '20814',
            state_id:   @state.id,
            country_id: @country.id,
            email: 'john@doe.com',
            vat_id: 'ab1235',
            reverse_charge_status: 'disabled'
          }
        end

        it "can update addresses and transition from address to delivery" do
          skip <<~MSG if ActiveRecord::Base.connection.adapter_name == "SQLite"
            SQLite adapter fails sometimes to provide a unique index for the convoluted chain
            of ActiveRecord persistence calls that happen on
            https://github.com/solidusio/solidus/blob/8b03161a1894a7d10c8d95f62c016da55027d2b0/core/app/models/spree/stock/simple_coordinator.rb#L83
          MSG

          put spree.api_checkout_path(order),
            params: { order_token: order.guest_token, order: {
              bill_address_attributes: address,
              ship_address_attributes: address
            } }
          expect(json_response['state']).to eq('delivery')
          expect(json_response['bill_address']['name']).to eq('John Doe')
          expect(json_response['bill_address']['email']).to eq('john@doe.com')
          expect(json_response['bill_address']['vat_id']).to eq('ab1235')
          expect(json_response['bill_address']['reverse_charge_status']).to eq('disabled')
          expect(json_response['ship_address']['name']).to eq('John Doe')
          expect(json_response['ship_address']['email']).to eq('john@doe.com')
          expect(json_response['ship_address']['vat_id']).to eq('ab1235')
          expect(json_response['ship_address']['reverse_charge_status']).to eq('disabled')

          expect(response.status).to eq(200)
        end

        # Regression Spec for https://github.com/spree/spree/issues/5389 and https://github.com/spree/spree/issues/5880
        it "can update addresses but not transition to delivery w/o shipping setup" do
          Spree::ShippingMethod.all.find_each(&:destroy)
          put spree.api_checkout_path(order),
            params: { order_token: order.guest_token, order: {
              bill_address_attributes: address,
              ship_address_attributes: address
            } }
          expect(json_response['error']).to eq(I18n.t(:could_not_transition, scope: "spree.api", resource: "order"))
          expect(response.status).to eq(422)
        end

        # Regression test for https://github.com/spree/spree/issues/4498
        it "does not contain duplicate variant data in delivery return" do
          skip <<~MSG if ActiveRecord::Base.connection.adapter_name == "SQLite"
            SQLite adapter fails sometimes to provide a unique index for the convoluted chain
            of ActiveRecord persistence calls that happen on
            https://github.com/solidusio/solidus/blob/8b03161a1894a7d10c8d95f62c016da55027d2b0/core/app/models/spree/stock/simple_coordinator.rb#L83
          MSG

          put spree.api_checkout_path(order),
            params: { order_token: order.guest_token, order: {
              bill_address_attributes: address,
              ship_address_attributes: address
            } }
          # Shipments manifests should not return the ENTIRE variant
          # This information is already present within the order's line items
          expect(json_response['shipments'].first['manifest'].first['variant']).to be_nil
          expect(json_response['shipments'].first['manifest'].first['variant_id']).to_not be_nil
        end
      end

      it "cannot change the stock location or tracking of a shipment in the delivery step" do
        order.update_column(:state, "delivery")
        shipment = create(:shipment, order:)
        shipment.refresh_rates
        shipping_rate = shipment.shipping_rates.where(selected: false).first
        other_stock_location = create(:stock_location)
        original_stock_location = shipment.stock_location
        original_tracking = shipment.tracking

        put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { shipments_attributes: { "0" => {
          id: shipment.id,
          selected_shipping_rate_id: shipping_rate.id,
          stock_location_id: other_stock_location.id,
          tracking: "SET-BY-CUSTOMER"
        } } } }

        expect(response.status).to eq(200)
        expect(shipment.reload.selected_shipping_rate).to eq(shipping_rate)
        expect(shipment.stock_location).to eq(original_stock_location)
        expect(shipment.tracking).to eq(original_tracking)
      end

      it "can update shipping method and transition from delivery to payment" do
        order.update_column(:state, "delivery")
        shipment = create(:shipment, order:)
        shipment.refresh_rates
        shipping_rate = shipment.shipping_rates.where(selected: false).first
        put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { shipments_attributes: { "0" => { selected_shipping_rate_id: shipping_rate.id, id: shipment.id } } } }
        expect(response.status).to eq(200)
        # Find the correct shipment...
        json_shipment = json_response['shipments'].detect { |value| value["id"] == shipment.id }
        # Find the correct shipping rate for that shipment...
        json_shipping_rate = json_shipment['shipping_rates'].detect { |value| value["id"] == shipping_rate.id }
        # ... And finally ensure that it's selected
        expect(json_shipping_rate['selected']).to be true
        # Order should automatically transfer to payment because all criteria are met
        expect(json_response['state']).to eq('payment')
      end

      it "can update payment method and transition from payment to confirm" do
        order.update_column(:state, "payment")
        allow_any_instance_of(Spree::PaymentMethod::BogusCreditCard).to receive(:source_required?).and_return(false)
        put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { payments_attributes: [{ payment_method_id: @payment_method.id }] } }
        expect(json_response['state']).to eq('confirm')
        expect(json_response['payments'][0]['payment_method']['name']).to eq(@payment_method.name)
        expect(json_response['payments'][0]['amount']).to eq(order.total.to_s)
        expect(response.status).to eq(200)
      end

      context "with disallowed payment method" do
        it "returns not found" do
          order.update_column(:state, "payment")
          allow_any_instance_of(Spree::PaymentMethod::BogusCreditCard).to receive(:source_required?).and_return(false)
          @payment_method.update!(available_to_users: false)
          expect {
            put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { payments_attributes: [{ payment_method_id: @payment_method.id }] } }
          }.not_to change { Spree::Payment.count }
          expect(response.status).to eq(404)
        end
      end

      it "returns errors when source is required and missing" do
        order.update_column(:state, "payment")
        put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { payments_attributes: [{ payment_method_id: @payment_method.id }] } }
        expect(response.status).to eq(422)
        source_errors = json_response['errors']['payments.source']
        expect(source_errors).to include("can't be blank")
      end

      describe 'setting the payment amount' do
        let(:order) { create(:order_with_line_items, state: :payment) }
        let(:params) do
          {
            order_token: order.guest_token,
            order: {
              payments_attributes: [
                {
                  payment_method_id: @payment_method.id.to_s,
                  source_attributes: attributes_for(:credit_card)
                }
              ]
            }
          }
        end

        it 'sets the payment amount to the order total' do
          put(spree.api_checkout_path(order), params:)
          expect(response.status).to eq(200)
          expect(json_response['payments'][0]['amount']).to eq(order.total.to_s)
        end

        context "when passing amounts for multiple payments" do
          let(:params) do
            {
              order_token: order.guest_token,
              order: {
                payments_attributes: [
                  { payment_method_id: @payment_method.id.to_s, amount: order.total, source_attributes: attributes_for(:credit_card) },
                  { payment_method_id: @payment_method.id.to_s, amount: 1, source_attributes: attributes_for(:credit_card) }
                ]
              }
            }
          end

          it "ignores the amounts and balances the payments against the order total" do
            put(spree.api_checkout_path(order), params:)
            expect(response.status).to eq(200)
            expect(order.reload.payments.valid.sum(:amount)).to eq(order.total)
          end
        end
      end

      describe 'payment method with source and transition from payment to confirm' do
        before do
          order.update_column(:state, "payment")
        end

        let(:params) do
          {
            order_token: order.guest_token,
            order: {
              payments_attributes: [
                {
                  payment_method_id: @payment_method.id.to_s,
                  source_attributes: attributes_for(:credit_card)
                }
              ]
            }
          }
        end

        it 'succeeds' do
          put(spree.api_checkout_path(order), params:)
          expect(response.status).to eq(200)
          expect(json_response['payments'][0]['payment_method']['name']).to eq(@payment_method.name)
          expect(json_response['payments'][0]['amount']).to eq(order.total.to_s)
        end
      end

      context 'when source is missing attributes' do
        before do
          order.update_column(:state, "payment")
        end

        let(:params) do
          {
            order_token: order.guest_token,
            order: {
              payments_attributes: [
                {
                  payment_method_id: @payment_method.id.to_s,
                  source_attributes: { name: "Spree" }
                }
              ]
            }
          }
        end

        it 'returns errors' do
          put(spree.api_checkout_path(order), params:)

          expect(response.status).to eq(422)
          cc_errors = json_response['errors']['payments.Credit Card']
          expect(cc_errors).to include("Card Number can't be blank")
          expect(cc_errors).to include("Month is not a number")
          expect(cc_errors).to include("Year is not a number")
          expect(cc_errors).to include("Verification Value can't be blank")
        end
      end

      context 'reusing a credit card' do
        before do
          order.update_column(:state, "payment")
        end

        let(:params) do
          {
            order_token: order.guest_token,
            order: {
              payments_attributes: [
                {
                  source_attributes: {
                    wallet_payment_source_id: wallet_payment_source.id.to_param,
                    verification_value: '456'
                  }
                }
              ]
            }
          }
        end

        let!(:wallet_payment_source) do
          order.user.wallet.add(credit_card)
        end

        let(:credit_card) do
          create(:credit_card, user_id: order.user_id, payment_method_id: @payment_method.id)
        end

        it 'succeeds' do
          # unfortunately the credit card gets reloaded by `@order.next` before
          # the controller action finishes so this is the best way I could think
          # of to test that the verification_value gets set.
          expect_any_instance_of(Spree::CreditCard).to(
            receive(:verification_value=).with('456').and_call_original
          )

          put(spree.api_checkout_path(order), params:)

          expect(response.status).to eq 200
          expect(order.credit_cards).to match_array [credit_card]
        end
      end

      context "reusing another user's gateway profile id" do
        before do
          order.update_column(:state, "payment")
          create(:credit_card, user: create(:user), gateway_payment_profile_id: "other-users-profile")
        end

        let(:params) do
          {
            order_token: order.guest_token,
            order: {
              payments_attributes: [
                {
                  payment_method_id: @payment_method.id.to_s,
                  source_attributes: { gateway_payment_profile_id: "other-users-profile" }
                }
              ]
            }
          }
        end

        it "does not create a payment" do
          expect { put(spree.api_checkout_path(order), params:) }.not_to change { Spree::Payment.count }
          expect(response.status).to eq 404
        end
      end

      context "reusing a guest's gateway profile id" do
        before do
          order.update_column(:state, "payment")
          create(:credit_card, user: nil, gateway_payment_profile_id: "guest-profile")
        end

        let(:params) do
          {
            order_token: order.guest_token,
            order: {
              payments_attributes: [
                {
                  payment_method_id: @payment_method.id.to_s,
                  source_attributes: { gateway_payment_profile_id: "guest-profile" }
                }
              ]
            }
          }
        end

        it "does not create a payment" do
          expect { put(spree.api_checkout_path(order), params:) }.not_to change { Spree::Payment.count }
          expect(response.status).to eq 404
        end
      end

      it "cannot update attributes of another step" do
        order.update_column(:state, "payment")

        params = {
          order_token: order.guest_token,
          order: {
            payments_attributes: [
              {
                payment_method_id: @payment_method.id.to_s,
                source_attributes: attributes_for(:credit_card)
              }
            ],
            ship_address_attributes: {
              zipcode: 'MALICIOUS ZIPCODE'
            }
          }
        }
        expect do
          put spree.api_checkout_path(order), params:
        end.not_to change { order.reload.ship_address.zipcode }
        expect(response.status).to eq(200)
      end

      it "returns the order if the order is already complete" do
        order.update_columns(completed_at: Time.current, state: 'complete')
        put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token }
        assert_unauthorized!
      end

      context "in delivery state" do
        let(:order) { create(:order_with_line_items, state: :delivery) }

        # Regression test for https://github.com/spree/spree/issues/3784
        it "can update the special instructions for an order" do
          instructions = "Don't drop it. (Please)"
          put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { special_instructions: instructions } }
          expect(json_response['special_instructions']).to eql(instructions)
        end
      end

      context "as an admin" do
        sign_in_as_admin!
        it "can assign a user to the order" do
          user = create(:user)
          # Need to pass email as well so that validations succeed
          put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { user_id: user.id, email: "guest@solidus.io" } }
          expect(response.status).to eq(200)
          expect(json_response['user_id']).to eq(user.id)
        end
      end

      context "when the current user can admin_update orders but cannot see users" do
        custom_authorization! do |_|
          can :admin_update, Spree::Order
        end

        it "cannot assign a user to the order" do
          user = create(:user)

          expect {
            put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { user_id: user.id, email: "guest@solidus.io" } }
          }.not_to change { order.reload.attributes.slice("user_id", "email", "state") }

          expect(response.status).to eq(404)
        end
      end

      context "when the current user can admin but cannot admin_update orders" do
        custom_authorization! do |_|
          can :admin, Spree::Order
          can :show, Spree.user_class
        end

        it "cannot assign a user to the order" do
          user = create(:user)

          expect {
            put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { user_id: user.id, email: "guest@solidus.io" } }
          }.not_to change { order.reload.user_id }
        end
      end

      it "can assign an email to the order" do
        put spree.api_checkout_path(order.to_param), params: { order_token: order.guest_token, order: { email: "guest@solidus.io" } }
        expect(json_response['email']).to eq("guest@solidus.io")
        expect(response.status).to eq(200)
      end

      context "when attempting to set a state on an order" do
        let(:payment_method) { create(:check_payment_method) }

        context "and arbitrary state setting is disabled" do
          before do
            stub_spree_preferences(Spree::Api::Config, allow_arbitrary_state_in_checkout: false)
          end

          it "allows setting a previous state" do
            order.update_column(:state, "confirm")
            put spree.api_checkout_path(order), params: { order_token: order.guest_token, state: "address" }
            expect(response.status).to eq(200)

            # We call order.next! after updating the order. So even though we
            # set the state to address, it will be advanced to delivery.
            expect(json_response["state"]).to eq("delivery")
          end

          it "allows setting the current state" do
            order.update_column(:state, "address")
            put spree.api_checkout_path(order), params: { order_token: order.guest_token, state: "address" }
            expect(response.status).to eq(200)
            expect(json_response["state"]).to eq("delivery")
          end

          it "does not allow setting a future state" do
            order.update_column(:state, "address")
            put spree.api_checkout_path(order), params: {
              order_token: order.guest_token,
              state: "payment",
              order: {
                payments_attributes: [{
                  payment_method_id: payment_method.id
                }]
              }
            }
            expect(response.status).to eq(422)
            expect(json_response["errors"]).to include("state" => ["Invalid state specified."])
          end
        end

        context "and arbitrary state setting is enabled" do
          before do
            stub_spree_preferences(Spree::Api::Config, allow_arbitrary_state_in_checkout: true)
          end

          it "allows setting a previous state" do
            order.update_column(:state, "confirm")
            put spree.api_checkout_path(order), params: { order_token: order.guest_token, state: "address" }
            expect(response.status).to eq(200)
            expect(json_response["state"]).to eq("delivery")
          end

          it "allows setting the current state" do
            order.update_column(:state, "address")
            put spree.api_checkout_path(order), params: { order_token: order.guest_token, state: "address" }
            expect(response.status).to eq(200)
            expect(json_response["state"]).to eq("delivery")
          end

          it "allows setting a future state" do
            order.update_column(:state, "address")
            put spree.api_checkout_path(order), params: {
              order_token: order.guest_token,
              state: "payment",
              order: {
                payments_attributes: [{
                  payment_method_id: payment_method.id
                }]
              }
            }
            expect(response.status).to eq(200)
            expect(json_response["state"]).to eq("confirm")
          end
        end
      end
    end

    context "PUT 'next'" do
      let!(:order) { create(:order_with_line_items) }
      it "cannot transition to address without a line item" do
        order.line_items.delete_all
        order.update_column(:email, "solidus@example.com")
        put spree.next_api_checkout_path(order), params: { order_token: order.guest_token }
        expect(response.status).to eq(422)
        expect(json_response["errors"]["base"]).to include(I18n.t('spree.there_are_no_items_for_this_order'))
      end

      it "can transition an order to the next state" do
        order.update_column(:email, "solidus@example.com")

        put spree.next_api_checkout_path(order), params: { order_token: order.guest_token }
        expect(response.status).to eq(200)
        expect(json_response['state']).to eq('address')
      end

      it "cannot transition if order email is blank" do
        order.update_columns(
          state: 'address',
          email: nil
        )
        put spree.next_api_checkout_path(order), params: { id: order.to_param, order_token: order.guest_token }
        expect(response.status).to eq(422)
        expect(json_response['error']).to match(/could not be transitioned/)
      end
    end

    context "complete" do
      context "with order in confirm state" do
        subject do
          put spree.complete_api_checkout_path(order), params:
        end

        let(:params) { { order_token: order.guest_token } }
        let(:order) { create(:order_with_line_items) }

        before do
          order.update_column(:state, "confirm")
        end

        it "can transition from confirm to complete" do
          allow_any_instance_of(Spree::Order).to receive_messages(payment_required?: false)
          subject
          expect(json_response['state']).to eq('complete')
          expect(response.status).to eq(200)
        end

        it "returns a sensible error when no payment method is specified" do
          subject
          expect(json_response["errors"]["base"]).to include(I18n.t('spree.no_payment_found'))
        end

        context "with mismatched expected_total" do
          let(:params) { super().merge(expected_total: order.total + 1) }

          it "returns an error if expected_total is present and does not match actual total" do
            subject
            expect(response.status).to eq(400)
            expect(json_response['errors']['expected_total']).to include(I18n.t('spree.api.order.expected_total_mismatch'))
          end
        end

        context 'when cannot complete' do
          let(:order) { create(:order) }

          before { order.update(state: 'cart') }

          it 'returns a state machine error' do
            subject

            expect(json_response['error']).to eq(I18n.t(:could_not_transition, scope: "spree.api", resource: 'order'))
            expect(response.status).to eq(422)
          end
        end
      end
    end

    context "PUT 'advance'" do
      let!(:order) { create(:order_with_line_items) }

      it 'continues to advance an order while it can move forward' do
        expect_any_instance_of(Spree::Order).to receive(:next).exactly(3).times.and_return(true, true, false)
        put spree.advance_api_checkout_path(order), params: { order_token: order.guest_token }
      end

      it 'returns the order' do
        put spree.advance_api_checkout_path(order), params: { order_token: order.guest_token }
        expect(json_response['id']).to eq(order.id)
      end
    end
  end
end
