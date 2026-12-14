# frozen_string_literal: true

require "rails_helper"

RSpec.describe Spree::PaymentMethod::BogusCreditCard, type: :model do
  let(:payment_method) { create :credit_card_payment_method }

  it "works as a payment method with a payment source" do
    expect {
      create :credit_card,
        payment_method:,
        gateway_customer_profile_id: "BGS-RERTERT"
    }.not_to raise_error
  end

  it "has one of every kind of supported preference type" do
    preference_types = payment_method.preferences.keys
      .map { payment_method.preference_type(_1) }
      .uniq

    # To make this class more valuable to developers as a test payment method,
    # it should have at least one of each preference type configured on it.
    expect(preference_types)
      .to contain_exactly(*Spree::Preferences::FORM_FIELD_TYPES, :array, :hash)
  end

  it "supports payment sync" do
    expect(payment_method.payment_sync_supported?).to be(true)
  end

  describe "#gateway_payment_state" do
    it "reports payments the gateway authorized as completed" do
      payment = build(:payment, payment_method:, state: "pending", response_code: described_class::AUTHORIZATION_CODE)

      expect(payment_method.gateway_payment_state(payment)).to eq("completed")
    end

    it "reports other payments in their current state" do
      payment = build(:payment, payment_method:, state: "checkout", response_code: nil)

      expect(payment_method.gateway_payment_state(payment)).to eq("checkout")
    end
  end
end
