# frozen_string_literal: true

require "spec_helper"

RSpec.describe "SolidusAdmin::OrdersController", type: :request do
  let(:admin_user) { create(:admin_user) }

  before do
    allow(SolidusAdmin::Config).to receive(:enable_alpha_features?).and_return(true)
    allow_any_instance_of(SolidusAdmin::BaseController).to receive(:spree_current_user).and_return(admin_user)
  end

  describe "GET #index" do
    let!(:processing_order) { create(:completed_order_with_totals) }
    let!(:pending_order) { create(:completed_order_with_pending_payment) }
    let!(:unpaid_order) { create(:completed_order_with_totals) }

    before do
      unpaid_order.recalculate
      create(:payment, order: processing_order, amount: 5, state: "processing")
      create(:payment, order: processing_order, amount: 5, state: "processing")
      create(:payment, order: processing_order, amount: 5, state: "pending")
    end

    def listed_orders_text
      Nokogiri::HTML(response.body).css("tbody tr").map(&:text).join(" ")
    end

    it "keeps bookmarked Store selections and distinct payment filter labels" do
      get solidus_admin.orders_path, params: {q: {g: {"3" => {
        m: "or", c: {"0" => {a: ["store_id"], p: "eq", v: [processing_order.store_id.to_s]}}
      }}}}

      document = Nokogiri::HTML(response.body)
      summaries = document.css("summary").map { |node| node.text.strip }
      expect(summaries).to include("Order Payment State", "Payment State")
      store_input = document.css("input").find do |node|
        node["name"] == "q[g][3][c][0][v][]" && node["value"] == processing_order.store_id.to_s
      end
      expect(store_input).not_to be_nil
      expect(store_input["checked"]).not_to be_nil
    end

    it "paginates matching orders without counting duplicate payments" do
      create_list(:completed_order_with_totals, 20).each do |order|
        create(:payment, order: order, amount: 5, state: "processing")
      end

      get solidus_admin.orders_path, params: {q: {payments_state_eq: "processing"}}
      first_page = Nokogiri::HTML(response.body).css("tbody tr").map(&:text)
      expect(first_page.size).to eq(20)

      get solidus_admin.orders_path, params: {q: {payments_state_eq: "processing"}, page: 2}
      second_page = Nokogiri::HTML(response.body).css("tbody tr").map(&:text)
      expect(second_page.size).to eq(1)
      expect(first_page & second_page).to be_empty
      expect(Spree::Order.ransack(payments_state_eq: "processing").result.count).to eq(21)
    end

    it "finds orders with any processing payment exactly once" do
      get solidus_admin.orders_path, params: {q: {payments_state_eq: "processing"}}

      expect(response).to have_http_status(:ok)
      expect(listed_orders_text.scan(processing_order.number).size).to eq(1)
      expect(listed_orders_text).not_to include(pending_order.number, unpaid_order.number)
    end

    it "combines payment states with OR within the payment filter" do
      get solidus_admin.orders_path, params: {q: {g: {"0" => {
        m: "or", c: {
          "0" => {a: ["payments_state"], p: "eq", v: ["processing"]},
          "1" => {a: ["payments_state"], p: "eq", v: ["pending"]}
        }
      }}}}

      expect(listed_orders_text.scan(processing_order.number).size).to eq(1)
      expect(listed_orders_text).to include(pending_order.number)
      expect(listed_orders_text).not_to include(unpaid_order.number)
    end

    it "combines the payment filter with the order's balance state" do
      get solidus_admin.orders_path, params: {q: {payments_state_eq: "processing", payment_state_eq: "balance_due"}}
      expect(listed_orders_text).to include(processing_order.number)

      get solidus_admin.orders_path, params: {q: {payments_state_eq: "processing", payment_state_eq: "paid"}}
      expect(listed_orders_text).not_to include(processing_order.number)
    end

    it "keeps orders without payments in the balance due filter" do
      get solidus_admin.orders_path, params: {q: {payment_state_eq: "balance_due"}}

      expect(listed_orders_text).to include(processing_order.number, pending_order.number, unpaid_order.number)
    end

    it "shows processing payments even when filtering for a different payment on the order" do
      get solidus_admin.orders_path, params: {q: {payments_state_eq: "pending"}}

      row = Nokogiri::HTML(response.body).css("tbody tr").find { |tr| tr.text.include?(processing_order.number) }
      expect(row.text).to include("Processing")
      expect(row.text).not_to include("Balance due")
    end

    it "loads payments for the list in one query" do
      expect { get solidus_admin.orders_path }
        .to make_database_queries(matching: /SELECT .*FROM .spree_payments./im, count: 1)
    end

    it "stops matching once all processing payments have completed" do
      processing_order.payments.processing.each(&:complete!)

      get solidus_admin.orders_path, params: {q: {payments_state_eq: "processing"}}

      expect(listed_orders_text).not_to include(processing_order.number, pending_order.number, unpaid_order.number)
    end
  end

  describe "GET #show" do
    let(:order) { create(:completed_order_with_totals, line_items_count: 3) }

    it "renders successfully" do
      get solidus_admin.order_path(order)
      expect(response).to have_http_status(:ok)
    end

    it "loads line item variants in a single query" do
      order
      expect { get solidus_admin.order_path(order) }
        .to make_database_queries(matching: /from .spree_variants..*\bid. IN \(/im, count: 1)
    end
  end

  describe "PATCH #update" do
    let(:order) { create(:order) }
    let(:customer) { create(:user) }

    it "assigns the customer to the order" do
      expect {
        patch solidus_admin.order_path(order), params: {order: {user_id: customer.id}}
      }.to change { order.reload.user }.to(customer)
    end

    context "when the admin cannot see users" do
      before do
        ability = Class.new do
          include CanCan::Ability

          def initialize
            can :manage, Spree::Order
          end
        end.new

        allow_any_instance_of(SolidusAdmin::BaseController).to receive(:current_ability).and_return(ability)
      end

      it "does not assign the customer to the order" do
        expect {
          patch solidus_admin.order_path(order), params: {order: {user_id: customer.id}}
        }.to raise_error(ActiveRecord::RecordNotFound)

        expect(order.reload.user).not_to eq(customer)
      end

      it "still updates an order when the current customer is resubmitted" do
        expect {
          patch solidus_admin.order_path(order), params: {order: {user_id: order.user_id, email: "changed@example.com"}}
        }.to change { order.reload.email }.to("changed@example.com")
      end
    end
  end

  describe "GET #customers_for" do
    let(:order) { create(:order) }
    let!(:customer) { create(:user, email: "customer@example.com") }

    it "lists customers" do
      get solidus_admin.customers_for_order_path(order)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("customer@example.com")
    end

    context "when the admin cannot see users" do
      before do
        ability = Class.new do
          include CanCan::Ability

          def initialize
            can :manage, Spree::Order
          end
        end.new

        allow_any_instance_of(SolidusAdmin::BaseController).to receive(:current_ability).and_return(ability)
      end

      it "does not list customers" do
        get solidus_admin.customers_for_order_path(order)

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("customer@example.com")
      end
    end
  end
end
