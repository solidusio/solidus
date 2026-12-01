# frozen_string_literal: true

require "spec_helper"

describe "Product variants", type: :feature do
  before do
    allow(SolidusAdmin::Config).to receive(:enable_alpha_features?) { true }
    sign_in create(:admin_user, email: "admin@example.com")
  end

  it "lists the product's variants", :js do
    product = create(:product, slug: "just-a-prod")
    create(:variant, product:, price: 12.34, option_values: [create(:option_value, presentation: "Cotton")])

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      expect(page).to have_css("td", text: "Cotton")
      expect(page).to have_css("td", text: "$12.34")
      expect(page).to have_css("td", text: "in stock")
    end
    expect(page).to be_axe_clean
  end

  it "deletes variants in batch", :js do
    product = create(:product, slug: "just-a-prod")
    create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])
    create(:variant, product:, option_values: [create(:option_value, presentation: "Polyester")])

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      select_row("Cotton")
      click_on "Delete"
    end
    within("dialog") { click_on "Delete" }

    expect(page).to have_content("One variant was successfully deleted.")
    within(panel(title: "Variants")) do
      expect(page).to have_no_content("Cotton")
      expect(page).to have_content("Polyester")
    end
  end
end
