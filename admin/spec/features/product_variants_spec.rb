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
      expect(page).to have_css("td", text: "available")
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
      within("tr", text: "Cotton") { expect(page).to have_css("span", exact_text: "7 available at 2 locations") }
    end
  end

  it "adds an image to a variant", :js do
    product = create(:product, slug: "just-a-prod")
    variant = create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])

    visit "/admin/products/just-a-prod"
    fill_in "Name", with: "Unsaved name"

    within(panel(title: "Variants")) do
      within("tr", text: "Cotton") { find_link("Add image").find("div").click }
    end
    attach_file("image_attachment", File.join(
      Spree::Core::Engine.root, "lib/spree/testing_support/fixtures/blank.jpg"
    ), make_visible: true)

    expect(page).not_to have_css("dialog")
    expect(page).to have_field("Name", with: "Unsaved name")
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
      fill_in "Search variant", with: "Cotton"

      expect(page).to have_no_content("Polyester")
      expect(page).to have_content("Cotton")

      find_field("Search variant").send_keys(:enter)
    end

    expect(page).to have_current_path(/option_values_presentation_cont%5D=Cotton/)
    expect(page).to have_no_content("Product was successfully updated")
  end

  it "shows stock available only at the chosen stock locations", :js do
    ny = create(:stock_location, name: "NY")
    la = create(:stock_location, name: "LA")
    product = create(:product, slug: "just-a-prod")
    variant = create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])
    variant.stock_items.find_by(stock_location: ny).set_count_on_hand(3)
    variant.stock_items.find_by(stock_location: la).set_count_on_hand(4)

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      within("tr", text: "Cotton") { expect(page).to have_content("7 available at 2 locations") }

      find("summary", text: "All locations").click
      check "LA"

      within("tr", text: "Cotton") { expect(page).to have_content("4 available at 1 location") }
      expect(page).to have_css("summary", text: "1 location")
      expect(page).to have_no_css("summary", text: "All locations")
    end
  end

  it "counts only chosen stock locations the variant is stocked at", :js do
    ny = create(:stock_location, name: "NY")
    create(:stock_location_without_variant_propagation, name: "SF")
    product = create(:product, slug: "just-a-prod")
    variant = create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])
    variant.stock_items.find_by(stock_location: ny).set_count_on_hand(3)

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      find("summary", text: "All locations").click
      check "NY"
      find("summary", text: "1 location").click
      check "SF"

      expect(page).to have_css("summary", text: "2 locations")
      within("tr", text: "Cotton") { expect(page).to have_content("3 available at 1 location") }
    end
  end

  it "hides variants without a stock item at the chosen stock locations", :js do
    create(:stock_location, name: "NY")
    sf = create(:stock_location_without_variant_propagation, name: "SF")
    product = create(:product, slug: "just-a-prod")
    create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])
    polyester = create(:variant, product:, option_values: [create(:option_value, presentation: "Polyester")])
    sf.propagate_variant(polyester)

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      expect(page).to have_css("td", text: "Cotton")

      find("summary", text: "All locations").click
      check "SF"

      expect(page).to have_no_css("td", text: "Cotton")
      within("tr", text: "Polyester") { expect(page).to have_content("0 available at 1 location") }
    end
  end

  it "adds a variant", :js do
    location = create(:stock_location, name: "Default Location")
    material = create(:option_type, presentation: "Material")
    create(:option_value, option_type: material, presentation: "Cotton")
    create(:product, slug: "just-a-prod", option_types: [material])

    visit "/admin/products/just-a-prod"
    fill_in "Name", with: "Unsaved name"

    click_on "Add variant"

    within("dialog") do
      expect(page).to have_content("New variant")
      expect(page).to have_no_button("Delete variant")
      expect(page).to have_content("USD")
    end
    expect(page).to be_axe_clean

    within("dialog") do
      solidus_select "Cotton", from: "Material"
      fill_in "Price", with: "12.34"
      fill_in "Default Location", with: "5"
      fill_in "SKU", with: "COTTON-1"
      click_on "Save variant"
    end

    expect(page).to have_content("Variant was successfully created.")
    expect(page).to have_field("Name", with: "Unsaved name")
    within(panel(title: "Variants")) do
      within("tr", text: "Cotton") do
        expect(page).to have_content("$12.34")
        expect(page).to have_content("5 available")
      end
    end
    expect(Spree::Variant.find_by(sku: "COTTON-1").stock_items.find_by(stock_location: location).count_on_hand).to eq(5)
  end

  it "shows errors in the modal when a variant can't be created", :js do
    create(:variant, sku: "TAKEN")
    create(:product, slug: "just-a-prod")

    visit "/admin/products/just-a-prod"
    click_on "Add variant"

    within("dialog") do
      fill_in "Price", with: "12.34"
      fill_in "SKU", with: "TAKEN"
      click_on "Save variant"

      expect(page).to have_content("has already been taken")
      expect(page).to have_field("Price", with: "12.34")
    end
    expect(page).to have_content("Media")
    expect(page).to have_content("Pricing")
  end

  it "filters variants by option value", :js do
    material = create(:option_type, presentation: "Material")
    cotton = create(:option_value, option_type: material, presentation: "Cotton")
    polyester = create(:option_value, option_type: material, presentation: "Polyester")
    product = create(:product, slug: "just-a-prod", option_types: [material])
    create(:variant, product:, option_values: [cotton])
    create(:variant, product:, option_values: [polyester])

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      expect(page).to have_css("td", text: "Polyester")

      find("summary", text: "Material").click
      check "Cotton"

      expect(page).to have_no_css("td", text: "Polyester")
      expect(page).to have_css("td", text: "Cotton")
    end
  end

  it "keeps unsaved product edits when searching and filtering variants", :js do
    material = create(:option_type, presentation: "Material")
    cotton = create(:option_value, option_type: material, presentation: "Cotton")
    polyester = create(:option_value, option_type: material, presentation: "Polyester")
    product = create(:product, name: "Saved name", slug: "just-a-prod", option_types: [material])
    create(:variant, product:, option_values: [cotton])
    create(:variant, product:, option_values: [polyester])

    visit "/admin/products/just-a-prod"
    fill_in "Name", with: "Unsaved name"

    within(panel(title: "Variants")) do
      fill_in "Search variant", with: "Cotton"
      expect(page).to have_no_css("td", text: "Polyester")
    end
    expect(page).to have_field("Name", with: "Unsaved name")
    expect(page).to have_current_path(/Cotton/)

    within(panel(title: "Variants")) do
      fill_in "Search variant", with: ""
      expect(page).to have_css("td", text: "Polyester")
      find("summary", text: "Material").click
      check "Polyester"
      expect(page).to have_no_css("td", text: "Cotton")
    end
    expect(page).to have_field("Name", with: "Unsaved name")
  end

  it "hides variants without a stock item at the chosen stock locations", :js do
    create(:stock_location, name: "NY")
    sf = create(:stock_location_without_variant_propagation, name: "SF")
    product = create(:product, slug: "just-a-prod")
    create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])
    polyester = create(:variant, product:, option_values: [create(:option_value, presentation: "Polyester")])
    sf.propagate_variant(polyester)

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      expect(page).to have_css("td", text: "Cotton")

      find("summary", text: "All locations").click
      check "SF"

      expect(page).to have_no_css("td", text: "Cotton")
      within("tr", text: "Polyester") { expect(page).to have_content("0 available at 1 location") }
    end
  end

  it "shows infinite availability for variants that don't track inventory", :js do
    ny = create(:stock_location, name: "NY")
    product = create(:product, slug: "just-a-prod")
    variant = create(:variant, product:, track_inventory: false, option_values: [create(:option_value, presentation: "Cotton")])
    variant.stock_items.find_by(stock_location: ny).set_count_on_hand(3)

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      within("tr", text: "Cotton") { expect(page).to have_content("∞ available at 1 location") }
    end
  end

  it "keeps the active filters after deleting or adding variants", :js do
    material = create(:option_type, presentation: "Material")
    cotton = create(:option_value, option_type: material, presentation: "Cotton")
    polyester = create(:option_value, option_type: material, presentation: "Polyester")
    wool = create(:option_value, option_type: material, presentation: "Wool")
    product = create(:product, slug: "just-a-prod", option_types: [material])
    create(:variant, product:, option_values: [cotton])
    create(:variant, product:, option_values: [polyester])
    create(:variant, product:, option_values: [wool])

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      find("summary", text: "Material").click
      check "Cotton"
      check "Polyester"
      expect(page).to have_no_css("td", text: "Wool")

      select_row("Cotton")
      click_on "Delete"
    end
    within("dialog") { click_on "Delete" }

    expect(page).to have_content("One variant was successfully deleted.")
    within(panel(title: "Variants")) do
      expect(page).to have_no_css("td", text: "Cotton")
      expect(page).to have_css("td", text: "Polyester")
      expect(page).to have_no_css("td", text: "Wool")
    end

    click_on "Add variant"
    within("dialog") do
      solidus_select "Wool", from: "Material"
      click_on "Save variant"
    end

    expect(page).to have_content("Variant was successfully created.")
    within(panel(title: "Variants")) do
      expect(page).to have_css("td", text: "Polyester")
      expect(page).to have_no_css("td", text: "Wool")
    end
  end

  it "combines stock location and option value filters", :js do
    create(:stock_location, name: "NY")
    sf = create(:stock_location_without_variant_propagation, name: "SF")
    material = create(:option_type, presentation: "Material")
    size = create(:option_type, presentation: "Size")
    cotton = create(:option_value, option_type: material, presentation: "Cotton")
    polyester = create(:option_value, option_type: material, presentation: "Polyester")
    small = create(:option_value, option_type: size, presentation: "Small")
    medium = create(:option_value, option_type: size, presentation: "Medium")
    product = create(:product, slug: "just-a-prod", option_types: [material, size])
    create(:variant, product:, option_values: [cotton, small])
    sf.propagate_variant(create(:variant, product:, option_values: [cotton, medium]))
    sf.propagate_variant(create(:variant, product:, option_values: [polyester, medium]))

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      find("summary", text: "All locations").click
      check "SF"
      expect(page).to have_no_css("td", text: "Small")

      find("summary", text: "Material").click
      check "Cotton"
      expect(page).to have_no_css("td", text: "Polyester")

      expect(page).to have_css("tbody tr", count: 1)
      within("tr", text: "Cotton") do
        expect(page).to have_content("Medium")
        expect(page).to have_content("0 available at 1 location")
      end
    end
  end

  it "edits a variant", :js do
    location = create(:stock_location, name: "NY")
    material = create(:option_type, presentation: "Material")
    cotton = create(:option_value, option_type: material, presentation: "Cotton")
    create(:option_value, option_type: material, presentation: "Polyester")
    product = create(:product, slug: "just-a-prod", option_types: [material])
    variant = create(:variant, product:, sku: "OLD-SKU", price: 10, option_values: [cotton])
    variant.stock_items.find_by(stock_location: location).set_count_on_hand(3)

    visit "/admin/products/just-a-prod"
    fill_in "Name", with: "Unsaved name"

    within(panel(title: "Variants")) { find("td", text: "Cotton").click }

    within("dialog") do
      expect(page).to have_content("Edit variant")
      expect(page).to have_field("SKU", with: "OLD-SKU")
      expect(page).to have_field("Price", with: "10.00")
      expect(page).to have_field("NY", with: "3")

      solidus_select "Polyester", from: "Material"
      fill_in "Price", with: "12.34"
      fill_in "NY", with: "5"
      fill_in "SKU", with: "NEW-SKU"
      click_on "Save variant"
    end

    expect(page).to have_content("Variant was successfully updated.")
    expect(page).to have_field("Name", with: "Unsaved name")
    within(panel(title: "Variants")) do
      within("tr", text: "Polyester") do
        expect(page).to have_content("$12.34")
        expect(page).to have_content("5 available at 1 location")
      end
    end
    expect(variant.reload.sku).to eq("NEW-SKU")
    expect(variant.stock_items.find_by(stock_location: location).stock_movements.pluck(:quantity)).to eq([2])
  end

  it "shows errors in the modal when a variant can't be updated", :js do
    create(:variant, sku: "TAKEN")
    product = create(:product, slug: "just-a-prod")
    create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])

    visit "/admin/products/just-a-prod"
    within(panel(title: "Variants")) { find("td", text: "Cotton").click }

    within("dialog") do
      fill_in "SKU", with: "TAKEN"
      click_on "Save variant"

      expect(page).to have_content("has already been taken")
    end
    expect(page).to have_content("Media")
  end

  it "hides search and filters when the product has no variants", :js do
    create(:product, slug: "just-a-prod")

    visit "/admin/products/just-a-prod"

    expect(page).to have_content("No Variants found")
    expect(page).to have_no_field("Search variant")
    expect(page).to have_no_css("summary", text: "All locations")
  end

  it "keeps search and filters when a search has no results", :js do
    product = create(:product, slug: "just-a-prod")
    create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])

    visit "/admin/products/just-a-prod"

    within(panel(title: "Variants")) do
      fill_in "Search variant", with: "Nothing matches"
      expect(page).to have_no_css("td", text: "Cotton")
      expect(page).to have_field("Search variant")
      expect(page).to have_css("summary", text: "All locations")
    end
  end

  it "deletes variants in batch", :js do
    product = create(:product, slug: "just-a-prod")
    create(:variant, product:, option_values: [create(:option_value, presentation: "Cotton")])
    create(:variant, product:, option_values: [create(:option_value, presentation: "Polyester")])

    visit "/admin/products/just-a-prod"
    fill_in "Name", with: "Unsaved name"

    within(panel(title: "Variants")) do
      select_row("Cotton")
      click_on "Delete"
    end
    within("dialog") { click_on "Delete" }

    expect(page).to have_content("One variant was successfully deleted.")
    expect(page).to have_field("Name", with: "Unsaved name")
    within(panel(title: "Variants")) do
      expect(page).to have_no_content("Cotton")
      expect(page).to have_content("Polyester")
    end
  end
end
