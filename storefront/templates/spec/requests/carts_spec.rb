# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Cart", type: :request do
  let!(:store) { create(:store) }
  let(:variant) { create(:variant) }

  context "#edit" do
    context "when guest user", with_guest_session: true do
      let(:order) { create(:order, user: nil, store: store) }

      it "renders the cart" do
        get cart_path

        expect(flash[:error]).to be_nil
        expect(response).to be_ok
      end
    end

    context "when logged in user", with_signed_in_user: true do
      let(:user) { create(:user) }

      it "builds a new valid order with complete meta-data" do
        get cart_path

        order = assigns[:order]

        aggregate_failures do
          expect(order).to be_valid
          expect(order).not_to be_persisted
          expect(order.store).to be_present
          expect(order.user).to eq(user)
          expect(order.created_by).to eq(user)
        end
      end
    end
  end

  context "#update" do
    subject { patch cart_path, params: }

    let(:order) { create(:order_with_line_items, user: nil, store: store) }

    context "with guest authorization", with_guest_session: true do
      context "with an invalid email" do
        let(:params) { {order: {email: ""}} }

        it "renders the edit view (on failure)" do
          # email validation is only after address state
          order.update_column(:state, "delivery")
          subject
          expect(response).to render_template :show
        end
      end

      context "with a valid email" do
        let(:params) { {order: {email: "test@email.com"}} }

        it "redirects to cart path (on success)" do
          subject
          expect(response).to redirect_to(cart_path)
        end
      end

      context "when checkout button is pressed" do
        let(:params) { {checkout: true} }

        it "advances the order" do
          expect do
            subject
          end.to change { order.reload.state }.from("cart").to("address")

          expect(response).to redirect_to checkout_state_path("address")
        end
      end

      context "when submitting a variant id for new and existing line items" do
        let(:line_item) { order.line_items.first }
        let(:new_variant) { create(:variant) }
        let(:new_line_item_variant) { create(:variant) }
        let(:params) {
          {
            order: {
              line_items_attributes: {
                "0" => {id: line_item.id, variant_id: new_variant.id},
                "1" => {variant_id: new_line_item_variant.id, quantity: 1}
              }
            }
          }
        }

        it "doesn't change the variant on the existing line item" do
          expect { subject }.not_to change { line_item.reload.variant_id }
        end

        it "creates a new line item" do
          expect { subject }
            .to change { order.reload.line_items.count }
            .by(1)

          expect(order.line_items.last.variant).to eq(new_line_item_variant)
        end
      end

      context "when sending payment attributes" do
        let(:check) { create(:check_payment_method) }
        let(:params) { {order: {payments_attributes: [{amount: 10.0, payment_method_id: check.id}]}} }

        it "does not allow creating a payment" do
          expect {
            subject
          }.not_to change { order.reload.payments.count }
        end
      end
    end
  end

  context "#empty", with_guest_session: true do
    let(:order) { create(:order_with_line_items, user: nil, store: store) }

    it "destroys line items in the current order" do
      put empty_cart_path

      expect(response).to redirect_to(cart_path)
      expect(order.reload.line_items).to be_blank
    end
  end

  context "when line items quantity is 0", with_guest_session: true do
    let(:order) { create(:order_with_line_items, user: nil, store: store) }
    let(:line_item) { order.line_items.first }

    it "removes line items on update" do
      expect(order.line_items.count).to eq 1

      patch cart_path, params: {order: {line_items_attributes: {"0" => {id: line_item.id, quantity: 0}}}}

      expect(order.reload.line_items.count).to eq 0
    end
  end
end
