# frozen_string_literal: true

require "spec_helper"

RSpec.describe SolidusAdmin::UI::Forms::MoneyField::Component, type: :component do
  let(:product) { Spree::Product.new(price: 19.99, cost_price: 1500, cost_currency: "JPY") }
  let(:form) { SolidusAdmin::FormBuilder.new(:product, product, vc_test_controller.view_context, {}) }

  it "renders the overview preview" do
    render_preview(:overview)
  end

  it "formats the amount for the currency and shows a fixed currency" do
    render_inline(described_class.new(form:, method: :price, currency: "EUR"))

    expect(page).to have_field("Master Price", type: "number", with: "19.99")
    expect(page).to have_text("EUR")
    expect(page).not_to have_select
  end

  it "renders a currency dropdown when given a currency method" do
    render_inline(described_class.new(form:, method: :cost_price, currency_method: :cost_currency, currencies: %w[USD EUR]))

    expect(page).to have_field("Cost Price", with: "1500")
    expect(page).to have_select("Cost Currency", options: %w[USD EUR JPY], selected: "JPY")
  end
end
