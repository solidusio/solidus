# frozen_string_literal: true

require "spec_helper"

describe "Display order", :js, type: :feature do
  before { sign_in create(:admin_user, email: "admin@example.com") }

  it "shows the products of the selected taxon" do
    categories = create(:taxonomy, name: "Categories")
    accessories = create(:taxon, name: "Accessories", taxonomy: categories, parent: categories.root)
    clothing = create(:taxon, name: "Clothing", taxonomy: categories, parent: categories.root)

    create(:product, name: "Tote Bag", taxons: [accessories])
    create(:product, name: "Sweater", taxons: [clothing])
    create(:product, name: "Scarf", taxons: [clothing])

    visit "/admin/taxons"

    within(panel(title: "Products")) do
      expect(page).to have_content("Select a category to order products")
    end

    expect(page).to be_axe_clean

    solidus_select "Categories -> Clothing", from: "Taxon"

    within(panel(title: "Clothing")) do
      expect(page).to have_css("li:nth-child(1)", text: "Sweater")
      expect(page).to have_css("li:nth-child(2)", text: "Scarf")
      expect(page).not_to have_content("Tote Bag")
    end
  end

  it "reorders the products of the selected taxon" do
    taxon = create(:taxon, name: "Clothing")
    sweater = create(:product, name: "Sweater", taxons: [taxon])
    scarf = create(:product, name: "Scarf", taxons: [taxon])

    visit "/admin/taxons?classification[taxon_id]=#{taxon.id}"

    within(panel(title: "Clothing")) do
      find("li", text: "Scarf").find(".handle").drag_to find("li", text: "Sweater")

      expect(page).to have_css("li:nth-child(1)", text: "Scarf")
      expect(page).to have_css("li:nth-child(2)", text: "Sweater")
    end

    page.document.synchronize do
      raise Capybara::ExpectationNotMet unless taxon.reload.products == [scarf, sweater]
    end
  end
end
