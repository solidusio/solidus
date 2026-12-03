# frozen_string_literal: true

require "rails_helper"

RSpec.describe Spree::Core::ControllerHelpers::Order, type: :controller do
  controller(ApplicationController) {
    include Spree::Core::ControllerHelpers::Store
    include Spree::Core::ControllerHelpers::Pricing
    include Spree::Core::ControllerHelpers::Auth
    include Spree::Core::ControllerHelpers::Order
  }

  let(:user) { create(:user) }
  let(:order) { create(:order, user:, store:) }
  let(:store) { create(:store) }

  before do
    allow(controller).to receive_messages(current_store: store)
    allow(controller).to receive_messages(current_pricing_options: Spree::Config.pricing_options_class.new(currency: Spree::Config.currency))
    allow(controller).to receive_messages(spree_current_user: user)
  end

  describe "#current_order" do
    context "create_order_if_necessary option is false" do
      let!(:order) { create :order, user:, store: }
      it "returns current order" do
        expect(controller.current_order).to eq order
      end
    end

    context "create_order_if_necessary option is true" do
      subject { controller.current_order(create_order_if_necessary: true) }

      it "creates new order" do
        expect {
          subject
        }.to change(Spree::Order, :count).from(0).to(1)
      end

      it "assigns the current_store id" do
        subject
        expect(Spree::Order.last.store_id).to eq store.id
      end

      it "records last_ip_address" do
        expect {
          subject
        }.to change {
          Spree::Order.last&.last_ip_address
        }.from(nil).to("0.0.0.0")
      end

      context "with a guest token cookie" do
        before { allow(controller).to receive_messages(cookies: double(signed: {guest_token: "guest-token"})) }

        it "gives the user's order a new guest token" do
          expect(subject.guest_token).to be_present
          expect(subject.guest_token).not_to eq "guest-token"
        end

        context "without a signed in user" do
          let(:user) { nil }

          it "uses the guest token from the cookie" do
            expect(subject.guest_token).to eq "guest-token"
          end
        end
      end
    end

    context "build_order_if_necessary option is true" do
      subject { controller.current_order(build_order_if_necessary: true) }

      it "builds a new order" do
        expect { subject }.not_to change(Spree::Order, :count).from(0)
        expect(subject).not_to be_persisted
      end

      it "assigns the current_store id" do
        expect(subject.store_id).to eq store.id
      end

      it "records last_ip_address" do
        expect(subject.last_ip_address).to eq("0.0.0.0")
      end
    end
  end

  describe "#associate_user" do
    before { allow(controller).to receive_messages(current_order: order) }
    context "user's email is blank" do
      let(:user) { create(:user, email: "") }
      it "calls Spree::Order#associate_user! method" do
        expect_any_instance_of(Spree::Order).to receive(:associate_user!)
        controller.associate_user
      end
    end
    context "user isn't blank" do
      it "does not calls Spree::Order#associate_user! method" do
        expect_any_instance_of(Spree::Order).not_to receive(:associate_user!)
        controller.associate_user
      end
    end
  end

  describe "#set_current_order" do
    let(:incomplete_order) { create(:order, store: incomplete_order_store, user:) }

    context "when current order not equal to users incomplete orders" do
      before { allow(controller).to receive_messages(current_order: order, last_incomplete_order: incomplete_order, cookies: double(signed: {guest_token: "guest_token"})) }

      context "an order from another store" do
        let(:incomplete_order_store) { create(:store) }

        it "doesnt call Spree::Order#merge! method" do
          expect(order).to_not receive(:merge!)
          controller.set_current_order
        end
      end
      context "an order from the same store" do
        let(:incomplete_order_store) { store }

        it "calls Spree::Order#merge! method" do
          expect(order).to receive(:merge!).with(incomplete_order, user)
          controller.set_current_order
        end
      end

      context "an order from the same store but not frontend viewable" do
        let(:incomplete_order_store) { store }
        let(:incomplete_order) { create(:order, store: incomplete_order_store, user:, frontend_viewable: false) }

        it "does not call Spree::Order#merge! method" do
          expect(order).not_to receive(:merge!)
          controller.set_current_order
        end
      end
    end
  end

  describe "#ip_address" do
    it "returns remote ip" do
      expect(controller.ip_address).to eq request.remote_ip
    end
  end
end
