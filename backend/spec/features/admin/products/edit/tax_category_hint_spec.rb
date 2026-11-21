# frozen_string_literal: true

require "spec_helper"

describe "Product tax category hint", type: :feature do
  stub_authorization!

  let(:product) { create(:product) }

  it "shows the default tax category name", js: true do
    create(:tax_category, name: "Clothing & Shoes", is_default: true)

    visit spree.edit_admin_product_path(product)
    find("[data-hook='admin_product_form_tax_category'] .hint-tooltip").hover

    expect(page).to have_css(".popover-body", text: "Default: Clothing & Shoes")
  end

  it "shows markup in the default tax category name as text", js: true do
    name = %(<img src="x">)
    create(:tax_category, name:, is_default: true)

    visit spree.edit_admin_product_path(product)
    find("[data-hook='admin_product_form_tax_category'] .hint-tooltip").hover

    expect(page).to have_css(".popover-body", text: "Default: #{name}")
    expect(page).to have_no_css(".popover-body img")
  end
end
