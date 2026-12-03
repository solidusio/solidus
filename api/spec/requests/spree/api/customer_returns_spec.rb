# frozen_string_literal: true

require 'spec_helper'

module Spree::Api
  describe 'Customer returns', type: :request do
    let!(:order) { create(:shipped_order) }
    let(:attributes) { [:id, :number, :stock_location_id] }

    before do
      stub_authentication!
    end

    context "as a non admin" do
      before do
        allow_any_instance_of(Spree::Order).to receive_messages user: create(:user)
      end

      it "cannot see any customer returns" do
        get spree.api_order_customer_returns_path(order)

        assert_unauthorized!
      end

      it "cannot see a single customer return" do
        get spree.api_order_customer_return_path(order, 1)

        assert_unauthorized!
      end

      it "cannot learn how to create a new customer return" do
        get spree.new_api_order_customer_return_path(order)

        assert_unauthorized!
      end

      it "cannot update a customer return" do
        put spree.api_order_customer_return_path(order, 0)

        assert_unauthorized!
      end

      it "cannot create a new customer return" do
        post spree.api_order_customer_returns_path(order)

        assert_unauthorized!
      end
    end

    context "as an admin" do
      sign_in_as_admin!

      it "can show customer return" do
        customer_return = FactoryBot.create(:customer_return)

        get spree.api_order_customer_return_path(customer_return.order, customer_return.id)

        expect(response.status).to eq(200)
        expect(json_response).to have_attributes(attributes)
      end

      it "can view admin_metadata" do
        customer_return = FactoryBot.create(:customer_return)

        get spree.api_order_customer_return_path(customer_return.order, customer_return.id)

        expect(json_response).to have_key('admin_metadata')
      end

      it "can get a list of customer returns" do
        FactoryBot.create(:customer_return, shipped_order: order)
        FactoryBot.create(:customer_return, shipped_order: order)

        get spree.api_order_customer_returns_path(order), params: { order_id: order.number }

        expect(response.status).to eq(200)

        customer_returns = json_response["customer_returns"]

        expect(customer_returns.first).to have_attributes(attributes)
        expect(customer_returns.first).not_to eq(customer_returns.last)
      end

      it 'can control the page size through a parameter' do
        FactoryBot.create(:customer_return, shipped_order: order)
        FactoryBot.create(:customer_return, shipped_order: order)

        get spree.api_order_customer_returns_path(order), params: { order_id: order.number, per_page: 1 }

        expect(json_response['count']).to eq(1)
        expect(json_response['current_page']).to eq(1)
        expect(json_response['pages']).to eq(2)
      end

      it 'can query the results through a parameter' do
        FactoryBot.create(:customer_return, shipped_order: order)
        expected_result = FactoryBot.create(:customer_return, number: 'CR12', shipped_order: order)

        get spree.api_order_customer_returns_path(order), params: { q: { number_eq: 'CR12' } }

        expect(json_response['count']).to eq(1)
        expect(json_response["customer_returns"].first['number']).to eq expected_result.number
      end

      it "can learn how to create a new customer return" do
        get spree.new_api_order_customer_return_path(order)

        expect(json_response["attributes"]).to eq(["id", "number", "stock_location_id", "created_at", "updated_at", "customer_metadata", "admin_metadata"])
      end

      it "can update a customer return" do
        initial_stock_location = FactoryBot.create(:stock_location)
        final_stock_location = FactoryBot.create(:stock_location)
        customer_return = FactoryBot.create(:customer_return, stock_location: initial_stock_location)

        put spree.api_order_customer_return_path(customer_return.order, customer_return.id), params: { order_id: customer_return.order.number, customer_return: { stock_location_id: final_stock_location.id } }

        expect(response.status).to eq(200)
        expect(json_response).to have_attributes(attributes)
        expect(json_response["stock_location_id"]).to eq final_stock_location.id
      end

      it "can update a customer return admin_metadata" do
        initial_stock_location = FactoryBot.create(:stock_location)
        final_stock_location = FactoryBot.create(:stock_location)
        customer_return = FactoryBot.create(:customer_return, stock_location: initial_stock_location)

        put spree.api_order_customer_return_path(customer_return.order, customer_return.id),
        params: {
          order_id: customer_return.order.number,
          customer_return: { stock_location_id: final_stock_location.id, admin_metadata: { 'order_number' => 'PN345678' } }
        }

        expect(response.status).to eq(200)
        expect(json_response).to have_attributes(attributes)
        expect(json_response["stock_location_id"]).to eq final_stock_location.id
        expect(json_response["admin_metadata"]).to eq({ 'order_number' => 'PN345678' })
      end

      context "when creating new return items" do
        it "can create a new customer return" do
          stock_location = FactoryBot.create(:stock_location)
          unit = order.inventory_units.first
          cr_params = { stock_location_id: stock_location.id,
                         return_items_attributes: [{
                           inventory_unit_id: unit.id,
                           reception_status_event: "receive",
                         }] }

          post spree.api_order_customer_returns_path(order), params: { order_id: order.number, customer_return: cr_params }

          expect(response.status).to eq(201)
          expect(json_response).to have_attributes(attributes)

          customer_return = Spree::CustomerReturn.last

          expect(customer_return.return_items.first.reception_status).to eql "received"
        end
      end

      context "when referencing existing return items" do
        subject do
          post(
            spree.api_order_customer_returns_path(order),
            params: {
              order_id: order.number,
              customer_return: customer_return_params
            }
          )
        end

        let(:stock_location) { create(:stock_location) }
        let(:inventory_unit) { create(:inventory_unit, state: "shipped") }
        let(:order) { inventory_unit.order }
        let(:return_item) do
          create(:return_item, inventory_unit:)
        end

        let(:customer_return_params) do
          {
            stock_location_id: stock_location.id,
            return_items_attributes: [return_item.attributes]
          }
        end

        it "can create a new customer return" do
          expect { subject }.to change { Spree::CustomerReturn.count }.
            from(0).to(1)

          expect(response).to have_http_status(:success)
          expect(json_response).to have_attributes(attributes)
        end

        it "does not change the reception status of the return item" do
          expect { subject }.
            to_not change { return_item.reload.reception_status }.
            from("awaiting")
        end

        context "with reception_status_event provided for return item" do
          let(:customer_return_params) do
            {
              stock_location_id: stock_location.id,
              return_items_attributes: [
                return_item.attributes.merge(reception_status_event: "receive")
              ]
            }
          end

          it "updates the reception status of the return item" do
            expect { subject }.
              to change { return_item.reload.reception_status }.
              from("awaiting").to("received")
          end
        end
      end
    end

    context "as a user who can only manage some customer returns" do
      let(:current_api_user) { create(:user) }
      let(:order) { create(:shipped_order, user: current_api_user) }
      let(:other_order) { create(:shipped_order) }
      let(:other_unit) { other_order.inventory_units.first }
      let(:other_return_item) { create(:return_item, inventory_unit: other_unit, return_authorization: nil) }
      let(:stock_location) { create(:stock_location) }

      custom_authorization! do |user|
        can :show, Spree::Order
        can :manage, Spree::CustomerReturn, return_items: { inventory_unit: { shipment: { order: { user_id: user.id } } } }
      end

      def create_customer_return(order, return_item_attributes)
        post spree.api_order_customer_returns_path(order), params: {
          customer_return: { stock_location_id: stock_location.id, return_items_attributes: [return_item_attributes] }
        }
      end

      it "can create a customer return for a permitted order" do
        create_customer_return(order, { inventory_unit_id: order.inventory_units.first.id, reception_status_event: "receive" })

        expect(response.status).to eq(201)
      end

      it "can create a customer return from an existing return item on a permitted order" do
        return_item = create(:return_item, inventory_unit: order.inventory_units.first, return_authorization: nil)
        create_customer_return(order, { id: return_item.id, inventory_unit_id: order.inventory_units.first.id })

        expect(response.status).to eq(201)
      end

      it "cannot create a customer return for another order" do
        create_customer_return(other_order, { inventory_unit_id: other_unit.id, reception_status_event: "receive" })

        assert_unauthorized!
        expect(other_unit.reload).to be_shipped
      end

      it "cannot use an existing return item from another order" do
        expect { create_customer_return(order, { id: other_return_item.id, amount: 0.01 }) }
          .not_to change { other_return_item.reload.attributes }

        assert_not_found!
      end

      it "cannot move a return item from another order to its own order" do
        expect { create_customer_return(order, { id: other_return_item.id, inventory_unit_id: order.inventory_units.first.id }) }
          .not_to change { other_return_item.reload.attributes }

        assert_not_found!
      end

      it "cannot return an inventory unit from another order" do
        create_customer_return(order, { inventory_unit_id: other_unit.id, reception_status_event: "receive" })

        assert_not_found!
        expect(other_unit.reload).to be_shipped
      end

      it "cannot move a return item to an inventory unit from another order" do
        return_item = create(:return_item, inventory_unit: order.inventory_units.first, return_authorization: nil)
        customer_return = create(:customer_return_without_return_items, return_items: [return_item])

        put spree.api_order_customer_return_path(order, customer_return), params: {
          customer_return: {
            return_items_attributes: [{ id: return_item.id, inventory_unit_id: other_unit.id, reception_status_event: "receive" }]
          }
        }

        expect(response.status).to eq(422)
        expect(other_unit.reload).to be_shipped
      end
    end

    context "as a user who can only manage customer returns at some stock locations" do
      let(:current_api_user) { create(:user) }
      let!(:stock_location) { create(:stock_location, code: "permitted") }
      let(:return_item) { create(:return_item, inventory_unit: order.inventory_units.first, return_authorization: nil) }

      custom_authorization! do |_user|
        can :show, Spree::Order
        can :manage, Spree::CustomerReturn, stock_location: { code: "permitted" }
      end

      subject do
        post spree.api_order_customer_returns_path(order), params: {
          customer_return: { stock_location_id: stock_location.id, return_items_attributes: [{ id: return_item.id, amount: 0.01 }] }
        }
      end

      it "can move a return item from a customer return at a permitted location" do
        create(:customer_return_without_return_items, stock_location:, return_items: [return_item])
        subject

        expect(response.status).to eq(201)
      end

      it "cannot move a return item from a customer return at another location" do
        create(:customer_return_without_return_items, stock_location: create(:stock_location), return_items: [return_item])

        expect { subject }.not_to change { return_item.reload.attributes }
        assert_unauthorized!
      end
    end
  end
end
