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
      expect(page).to have_content("Showing 1 variant")
      expect(page).to have_css("td", text: "Cotton")
      expect(page).to have_css("td", text: "$12.34")
      expect(page).to have_css("td", text: "available at")
    end
    expect(page).to be_axe_clean
  end

  it "shows how many units are available at how many active stock locations", :js do
    ny = create(:stock_location, name: "NY")
    la = create(:stock_location, name: "LA")
    inactive = create(:stock_location, name: "Closed")
    product = create(:product, slug: "just-a-prod")
    variant = create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])
    variant.stock_items.find_by(stock_location: ny).set_count_on_hand(3)
    variant.stock_items.find_by(stock_location: la).set_count_on_hand(4)
    variant.stock_items.find_by(stock_location: inactive).set_count_on_hand(100)
    inactive.update!(active: false)

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      expect(page).to have_css("tr", text: "Cotton")
      within("tr", text: "Cotton") { expect(page).to have_content("7 available at 2 locations") }
    end
  end

  it "adds an image to a variant", :js do
    product = create(:product, slug: "just-a-prod")
    variant = create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      within("tr", text: "Cotton") { find_link("Add image").find("div").click }
    end
    attach_file("image_attachment", File.join(
      Spree::Core::Engine.root, "lib/spree/testing_support/fixtures/blank.jpg"
    ), make_visible: true)

    expect(page).not_to have_css("dialog")
    expect(variant.images.count).to eq(1)
    expect(product.master.images.count).to eq(0)
  end

  it "does not link to the image uploader when a variant has an image", :js do
    product = create(:product, slug: "just-a-prod")
    create(:variant, product:, images: [create(:image)], option_values: [create(:option_value, presentation: "Cotton")])

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      within("tr", text: "Cotton") { expect(page).to have_no_link("Add image") }
    end
  end

  it "searches variants", :js do
    product = create(:product, slug: "just-a-prod")
    create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])
    create(:variant, product:, option_values: [create(:option_value, presentation: "Polyester")])

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      fill_in "Search all Variants", with: "Cotton"

      expect(page).to have_no_content("Polyester")
      expect(page).to have_content("Cotton")

      find_field("Search all Variants").send_keys(:enter)
    end

    expect(page).to have_current_path(/option_values_presentation_cont%5D=Cotton/)
    expect(page).to have_no_content("Product was successfully updated")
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
