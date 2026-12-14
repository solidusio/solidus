# frozen_string_literal: true

require "rails_helper"

RSpec.describe Spree::Payment::Synchronization do
  let(:syncable_payment_method_class) do
    Class.new(Spree::PaymentMethod::Check) do
      class_attribute :gateway_states, default: {}

      def payment_sync_supported?
        true
      end

      def gateway_payment_state(payment)
        gateway_states[payment.response_code]
      end
    end
  end

  let(:payment_method) { SyncablePaymentMethod.create!(name: "Syncable") }
  let(:order) { create(:order) }

  before do
    stub_const("SyncablePaymentMethod", syncable_payment_method_class)
  end

  def create_payment(state:, response_code:, gateway_state:, payment_method: self.payment_method)
    SyncablePaymentMethod.gateway_states[response_code] = gateway_state
    create(:check_payment, order:, payment_method:, state:, response_code:)
  end

  describe "#sync" do
    subject(:sync) { described_class.new.sync(order) }

    it "transitions a payment to the gateway's state" do
      payment = create_payment(state: "pending", response_code: "ch_1", gateway_state: "completed")

      sync

      expect(payment.reload.state).to eq("completed")
    end

    it "leaves a payment that already matches the gateway alone" do
      payment = create_payment(state: "processing", response_code: "ch_1", gateway_state: "processing")

      expect { sync }.not_to change { payment.reload.updated_at }
    end

    it "skips payments whose payment method doesn't support sync" do
      payment = create(:check_payment, order:, state: "pending")

      sync

      expect(payment.reload.state).to eq("pending")
    end
  end

  describe "Spree::Config.payment_synchronizer" do
    it "is a synchronization by default" do
      expect(Spree::Config.payment_synchronizer).to be_a(described_class)
    end
  end
end
