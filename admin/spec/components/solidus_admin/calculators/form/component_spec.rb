# frozen_string_literal: true

require "spec_helper"

RSpec.describe SolidusAdmin::Calculators::Form::Component, type: :component do
  let(:form) do
    ActionView::Helpers::FormBuilder.new("tax_rate", form_object, vc_test_controller.view_context, {})
  end
  let(:form_object) { Spree::TaxRate.new(calculator: Spree::Calculator::Shipping::FlatRate.new) }

  it "names preference fields after the form object" do
    render_inline(described_class.new(form:, calculators: [Spree::Calculator::Shipping::FlatRate]))

    expect(page).to have_css("[name='tax_rate[calculator_attributes][preferred_amount]']", visible: :all)
    expect(page).not_to have_css("[name^='shipping_method']", visible: :all)
  end
end
