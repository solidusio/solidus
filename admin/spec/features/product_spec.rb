# frozen_string_literal: true

require "spec_helper"
require "solidus_admin/testing_support/shared_examples/moveable"

describe "Product", type: :feature do
  before do
    allow(SolidusAdmin::Config).to receive(:enable_alpha_features?) { true }
    sign_in create(:admin_user, email: "admin@example.com")
  end

  it "lists products", :js do
    create(:product, name: "Just a product", slug: "just-a-prod", price: 19.99)

    visit "/admin/products/just-a-prod"

    expect(page).to have_content("Just a product")
    expect(page).to have_content("SEO")
    expect(page).to have_content("Media")
    expect(page).to have_content("Pricing")
    expect(page).to have_content("Stock")
    expect(page).to have_content("Shipping")
    expect(page).to have_content("Options")
    expect(page).to have_content("Specifications")
    expect(page).to have_content("Publishing")
    expect(page).to have_content("Product organization")
    expect(page).to be_axe_clean
  end

  it "redirects the edit route to the show path" do
    create(:product, slug: "just-a-prod")

    visit "/admin/products/just-a-prod/edit"

    expect(page).to have_current_path("/admin/products/just-a-prod")
  end

  describe "creating a new product", :js do
    before do
      create(:shipping_category, name: "Default Shipping")
      create(:tax_category, name: "Default Tax", is_default: true)
    end

    it "creates a new product from the products index" do
      visit "/admin/products"
      click_on "Add new"

      expect(page).to have_current_path("/admin/products/new")

      fill_in "Name", with: "Just a product"
      fill_in "Master Price", with: "19.99"
      solidus_select "Default Shipping", from: "Shipping category"
      within("header") { click_button "Save" }

      expect(page).to have_content("Product was successfully created.")
      expect(page).to have_content("Just a product")
      expect(Spree::Product.count).to eq(1)
    end

    it "generates the slug from the product name" do
      visit "/admin/products/new"

      fill_in "Name", with: "Just a product"
      fill_in "Master Price", with: "19.99"
      solidus_select "Default Shipping", from: "Shipping category"
      within("header") { click_button "Save" }

      expect(page).to have_current_path("/admin/products/just-a-product")
      expect(Spree::Product.last.slug).to eq("just-a-product")
    end

    it "shows validation errors" do
      visit "/admin/products/new"

      fill_in "Name", with: ""
      within("header") { click_button "Save" }

      expect(page).to have_content("Name can't be blank")
      expect(Spree::Product.count).to eq(0)
    end

    it "shows the product form panels" do
      visit "/admin/products/new"

      expect(find("aside")).to have_css("section", text: "Pricing")

      expect(page).to have_content("SEO")
      expect(page).to have_content("Pricing")
      expect(page).to have_content("Stock")
      expect(page).to have_content("Shipping")
      expect(page).to have_content("Options")
      expect(page).to have_content("Publishing")
      expect(page).to have_content("Product organization")
      expect(page).to be_axe_clean
    end
  end

  it "can update a product", :js do
    create(:product, name: "Just a product", slug: "just-a-prod", price: 19.99)

    visit "/admin/products/just-a-prod"

    fill_in "Name", with: "Just a product (updated)"
    uncheck "Promotable"
    within("header") { click_button "Save" }

    expect(page).to have_content("Just a product (updated)")
    expect(checkbox("Promotable")).not_to be_checked

    fill_in "Name", with: ""
    within("header") { click_button "Save" }

    expect(page).to have_content("Name can't be blank")
    expect(page).to be_axe_clean
  end

  describe "option types", :js do
    before do
      create(:option_type, name: "clothing-size", presentation: "Size").tap do |option_type|
        option_type.option_values << [
          create(:option_value, name: "S", presentation: "Small"),
          create(:option_value, name: "M", presentation: "Medium")
        ]
      end

      create(:option_type, name: "clothing-color", presentation: "Color").tap do |option_type|
        option_type.option_values << [
          create(:option_value, name: "brown", presentation: "Brown"),
          create(:option_value, name: "red", presentation: "Red")
        ]
      end
    end

    let!(:product) { create(:product, name: "Just a product", slug: "just-a-prod", price: 19.99) }

    it "updates option types" do
      visit "/admin/products/just-a-prod"
      solidus_select(%w[clothing-size:Size clothing-color:Color], from: "Option Types")
      options_panel = panel(title: "Options")

      # FIXME: There is some kind of minor issue with this form that prevents
      # the headless browser running in CI from successfully clicking "Save"
      # within the options panel:
      #
      #    within(options_panel) { click_on "Save" } # Doesn't work. :-(
      #
      # If you can figure out why, please resolve this FIXME! Until then,
      # we can save using the button in the header.
      within("header") { click_on "Save" }

      expect(options_panel).to have_content("clothing-size:Size")
      expect(options_panel).to have_content("S:Small")
      expect(options_panel).to have_content("M:Medium")
      expect(options_panel).to have_content("clothing-color:Color")
      expect(options_panel).to have_content("brown:Brown")
      expect(options_panel).to have_content("red:Red")

      solidus_unselect(%w[clothing-size:Size clothing-color:Color], from: "Option Types")
      within(options_panel) { click_on "Save" }

      expect(options_panel).not_to have_content("clothing-size:Size")
      expect(options_panel).not_to have_content("S:Small")
      expect(options_panel).not_to have_content("M:Medium")
      expect(options_panel).not_to have_content("clothing-color:Color")
      expect(options_panel).not_to have_content("brown:Brown")
      expect(options_panel).not_to have_content("red:Red")
    end

    context "clicking on Edit" do
      it "leads to option type edit page" do
        option_type = create(:option_type)
        product.option_types << option_type
        visit "/admin/products/just-a-prod"

        within(panel(title: "Options")) { click_on "Edit" }
        expect(page).to have_current_path("/admin/option_types/#{option_type.id}/edit")
      end
    end

    context "clicking on Manage option types" do
      it "leads to option types index page" do
        visit "/admin/products/just-a-prod"

        within(panel(title: "Options")) { click_on "Manage option types" }
        expect(page).to have_current_path("/admin/option_types")
      end
    end

    it_behaves_like "features: sortable" do
      let(:product) { create(:product) }
      let(:factory) { :option_type }
      let(:factory_attrs) { {products: [product]} }
      let(:displayed_attribute) { :name }
      let(:handle) { ".handle" }
      let(:path) { solidus_admin.product_path(product) }
    end
  end

  describe "specifications", :js do
    let!(:product) { create(:product, name: "Just a product", slug: "just-a-prod", price: 19.99) }

    it "shows the product properties in position order" do
      brand = create(:property, name: "brand", presentation: "Brand")
      gender = create(:property, name: "gender", presentation: "Gender")
      create(:product_property, product:, property: brand, value: "Solidus", position: 2)
      create(:product_property, product:, property: gender, value: "Unisex", position: 1)

      visit "/admin/products/just-a-prod"
      specifications_panel = panel(title: "Specifications")

      expect(specifications_panel).to have_content("General")
      expect(specifications_panel.text).to match(/Gender:Unisex.*Brand:Solidus/m)
      expect(page).to be_axe_clean
    end

    it "shows the variant property rules grouped by option value" do
      color = create(:option_type, name: "clothing-color", presentation: "Color")
      red = create(:option_value, option_type: color, name: "red", presentation: "Red")
      washing = create(:property, name: "washing", presentation: "Washing Instructions")
      rule = product.variant_property_rules.create!(option_values: [red])
      rule.values.create!(property: washing, value: "Max 30°")

      visit "/admin/products/just-a-prod"
      specifications_panel = panel(title: "Specifications")

      expect(specifications_panel).to have_content("Color: Red")
      expect(specifications_panel).to have_content("Washing Instructions:Max 30°")
      expect(specifications_panel).to have_content("General")
      expect(specifications_panel).to have_content("No specifications yet")
    end

    it "edits the general specifications in a dialog" do
      brand = create(:property, name: "brand", presentation: "Brand")
      gender = create(:property, name: "gender", presentation: "Gender")
      create(:product_property, product:, property: brand, value: "Solidus")
      create(:product_property, product:, property: gender, value: "Unisex")

      visit "/admin/products/just-a-prod"
      fill_in "Name", with: "Just a product (unsaved)"
      within(panel(title: "Specifications")) { click_on "Edit" }

      specifications_dialog = dialog(text: "Edit specifications")
      expect(page).to be_axe_clean

      within(specifications_dialog) do
        find_field("Value", with: "Solidus").fill_in(with: "Solidus Inc")
        rows = find("#specification_rows").all(:xpath, "./*")
        within(rows.last) { check "Remove", allow_label_click: true }
        expect(rows.last).to have_checked_field("Remove", visible: :all)
        click_on "Add specification"
        find_field("Property name", with: "").fill_in(with: "care")
        all(:field, "Value").last.fill_in(with: "Dry clean only")
        expect(page).to have_current_path("/admin/products/just-a-prod")
        click_on "Save"
      end

      expect(page).to have_content("Product specifications were successfully updated.")
      expect(page).not_to have_css("dialog")

      specifications_panel = panel(title: "Specifications")
      expect(specifications_panel).to have_content("Brand:Solidus Inc")
      expect(specifications_panel).to have_content("care:Dry clean only")
      expect(specifications_panel).not_to have_content("Gender:Unisex")
      expect(find_field("Name").value).to eq("Just a product (unsaved)")
    end

    it "reorders the general specifications by dragging" do
      brand = create(:property, name: "brand", presentation: "Brand")
      gender = create(:property, name: "gender", presentation: "Gender")
      create(:product_property, product:, property: brand, value: "Solidus", position: 1)
      create(:product_property, product:, property: gender, value: "Unisex", position: 2)

      visit "/admin/products/just-a-prod"
      within(panel(title: "Specifications")) { click_on "Edit" }

      within(dialog(text: "Edit specifications")) do
        rows = find("[data-controller='sortable']").all(:xpath, "./*")
        rows.last.find(".handle").drag_to(rows.first)
        expect(find("[data-controller='sortable']").all(:xpath, "./*").first).to have_field("Value", with: "Unisex")
        click_on "Save"
      end

      expect(page).to have_content("Product specifications were successfully updated.")
      expect(panel(title: "Specifications").text).to match(/Gender:Unisex.*Brand:Solidus/m)
      expect(product.product_properties.reload.map { |product_property| [product_property.property_name, product_property.position] })
        .to eq([["gender", 1], ["brand", 2]])
    end

    it "places the added specifications after the existing ones" do
      brand = create(:property, name: "brand", presentation: "Brand")
      create(:product_property, product:, property: brand, value: "Solidus", position: 1)

      visit "/admin/products/just-a-prod"
      within(panel(title: "Specifications")) { click_on "Edit" }

      within(dialog(text: "Edit specifications")) do
        click_on "Add specification"
        find_field("Property name", with: "").fill_in(with: "care")
        all(:field, "Value").last.fill_in(with: "Dry clean only")
        click_on "Add specification"
        find_field("Property name", with: "").fill_in(with: "origin")
        all(:field, "Value").last.fill_in(with: "Italy")
        click_on "Save"
      end

      expect(page).to have_content("Product specifications were successfully updated.")
      expect(product.product_properties.reload.map { |product_property| [product_property.property_name, product_property.position] })
        .to eq([["brand", 1], ["care", 2], ["origin", 3]])
    end

    context "with variant property rules" do
      let(:size) { create(:option_type, name: "clothing-size", presentation: "Size") }
      let(:color) { create(:option_type, name: "clothing-color", presentation: "Color") }
      let(:small) { create(:option_value, option_type: size, name: "S", presentation: "Small") }
      let(:medium) { create(:option_value, option_type: size, name: "M", presentation: "Medium") }
      let(:brown) { create(:option_value, option_type: color, name: "brown", presentation: "Brown") }
      let(:red) { create(:option_value, option_type: color, name: "red", presentation: "Red") }

      before do
        product.option_types = [size, color]
        [small, medium].product([brown, red]).each do |option_values|
          create(:variant, product:, option_values:)
        end
      end

      it "adds, edits and deletes a specification group in a dialog" do
        visit "/admin/products/just-a-prod"
        within(panel(title: "Specifications")) { click_on "Add specification group" }

        specifications_dialog = dialog(text: "Add specifications")
        expect(specifications_dialog).to have_content("Currently matches 0 of 4 variants")
        expect(page).to be_axe_clean

        within(specifications_dialog) do
          solidus_select ["Size: Small", "Color: Red"], from: "Applies to variants with"
          find(".modal-title").click
          switch "Require all selected option values", on: true
          click_on "Add specification"
          find_field("Property name", with: "").fill_in(with: "care")
          all(:field, "Value").last.fill_in(with: "Dry clean only")
          click_on "Save"
        end

        expect(page).to have_content("Specification group was successfully created.")
        expect(page).not_to have_css("dialog")

        specifications_panel = panel(title: "Specifications")
        expect(specifications_panel).to have_content("Size: Small + Color: Red")
        expect(specifications_panel).to have_content("1 of 4 variants")
        expect(specifications_panel).to have_content("care:Dry clean only")

        within(specifications_panel) { all(:link, "Edit").last.click }
        specifications_dialog = dialog(text: "Edit specifications")
        expect(specifications_dialog).to have_content("Currently matches 1 of 4 variants")

        within(specifications_dialog) do
          solidus_unselect "Size: Small", from: "Applies to variants with"
          find(".modal-title").click
          switch "Require all selected option values", on: false
          click_on "Save"
        end

        expect(page).to have_content("Specification group was successfully updated.")
        expect(specifications_panel).to have_content("Color: Red")
        expect(specifications_panel).not_to have_content("Size: Small")
        expect(specifications_panel).to have_content("2 of 4 variants")

        within(specifications_panel) { all(:link, "Edit").last.click }
        accept_turbo_confirm("Are you sure you want to delete this specification group?") do
          within(dialog(text: "Edit specifications")) { click_on "Delete" }
        end

        expect(page).to have_content("Specification group was successfully removed.")
        expect(specifications_panel).not_to have_content("Color: Red")
        expect(Spree::VariantPropertyRule.count).to eq(0)
      end

      it "reorders the specifications of a group by dragging" do
        rule = product.variant_property_rules.create!(option_values: [red])
        brand = create(:property, name: "brand", presentation: "Brand")
        gender = create(:property, name: "gender", presentation: "Gender")
        care = create(:property, name: "care", presentation: "Care")
        rule.values.create!(property: brand, value: "Solidus", position: 1)
        rule.values.create!(property: gender, value: "Unisex", position: 2)
        rule.values.create!(property: care, value: "Dry clean only", position: 3)

        visit "/admin/products/just-a-prod"
        within(panel(title: "Specifications")) { all(:link, "Edit").last.click }

        within(dialog(text: "Edit specifications")) do
          rows = find("[data-controller='sortable']").all(:xpath, "./*")
          within(rows.first) { check "Remove", allow_label_click: true }
          rows.last.find(".handle").drag_to(rows.first)
          expect(find("[data-controller='sortable']").all(:xpath, "./*", visible: :all).first)
            .to have_field("Value", with: "Dry clean only", visible: :all)
          click_on "Save"
        end

        expect(page).to have_content("Specification group was successfully updated.")
        expect(panel(title: "Specifications").text).to match(/Care:Dry clean only.*Gender:Unisex/m)
        expect(panel(title: "Specifications")).not_to have_content("Brand:Solidus")
        expect(rule.values.reload.map { |value| [value.property_name, value.position] })
          .to eq([["care", 1], ["gender", 2]])
      end

      it "requires at least one option value" do
        visit "/admin/products/just-a-prod"
        within(panel(title: "Specifications")) { click_on "Add specification group" }

        within(dialog(text: "Add specifications")) do
          click_on "Add specification"
          find_field("Property name", with: "").fill_in(with: "care")
          all(:field, "Value").last.fill_in(with: "Dry clean only")
          click_on "Save"
        end

        expect(dialog(text: "Add specifications")).to have_content("Option values can't be blank")
        expect(Spree::VariantPropertyRule.count).to eq(0)
      end
    end
  end

  describe "pricing", :js do
    before do
      allow(Spree::Config).to receive(:available_currencies) { [Money::Currency.find("USD"), Money::Currency.find("EUR")] }
    end

    let!(:product) { create(:product, slug: "just-a-prod", price: 19.99, cost_price: 17) }

    it "formats amounts as currency and lets the cost currency be chosen" do
      visit "/admin/products/just-a-prod"

      expect(find("aside")).to have_css("section", text: "Pricing")

      within(panel(title: "Pricing")) do
        expect(page).to have_field("Master Price", with: "19.99")
        expect(page).to have_field("Cost Price", with: "17.00")
        expect(page).to have_select("Cost Currency", options: %w[USD EUR], selected: "USD")
        expect(find_field("Cost Price").sibling("span")).to have_text("$")

        fill_in "Cost Price", with: "12.50"
        select "EUR", from: "Cost Currency"
        expect(find_field("Cost Price").sibling("span")).to have_text("€")
      end
      within("header") { click_on "Save" }

      expect(page).to have_content("Product was successfully updated.")
      expect(product.reload.cost_price).to eq(12.5)
      expect(product.cost_currency).to eq("EUR")
      expect(page).to be_axe_clean
    end
  end

  describe "product organization", :js do
    let(:taxonomy) { create(:taxonomy, name: "Apparel") }
    let(:root_taxon) { taxonomy.root }
    let!(:child_taxon) { create(:taxon, name: "Caps", parent: root_taxon) }
    let!(:product) { create(:product, name: "Just a product", slug: "just-a-prod", price: 19.99) }

    describe "assigning categories" do
      it "assigns product categories" do
        visit "/admin/products/just-a-prod"
        expect(solidus_select_control("Categories").text).to be_empty

        solidus_select ["Apparel", "Apparel -> Caps"], from: "Categories"

        within("header") { click_on "Save" }
        expect(page).to have_content("Product was successfully updated.")

        visit "/admin/products/just-a-prod"
        expect(solidus_select_control("Categories")).to have_content("Apparel")
        expect(solidus_select_control("Categories")).to have_content("Caps")
      end

      it "unassigns product categories" do
        product.taxons << root_taxon

        visit "/admin/products/just-a-prod"
        solidus_unselect "Apparel", from: "Categories"
        within("header") { click_on "Save" }
        expect(page).to have_content("Product was successfully updated.")

        visit "/admin/products/just-a-prod"
        expect(solidus_select_control("Categories").text).to be_empty
      end
    end

    context "adding new category" do
      it "creates new category and assigns it to product" do
        visit "/admin/products/just-a-prod"
        click_on "Add new category"
        expect(page).to have_content("New Category")

        within(dialog(text: "New Category")) do
          fill_in "Name", with: "Jackets"
          solidus_select "Apparel", from: "Parent Category"
          click_on "Add Category"
        end

        expect(page).to have_content("Product category was successfully added.")
        expect(page).not_to have_css("dialog")
        expect(page).not_to have_content("New Category")
        expect(solidus_select_control("Categories")).to have_content("Jackets")
      end

      context "with invalid attributes" do
        let(:new_category_dialog) { dialog text: "New Category" }
        context "with blank name" do
          it "shows error" do
            visit "/admin/products/just-a-prod"
            click_on "Add new category"

            within new_category_dialog do
              click_on "Add Category"
            end

            expect(new_category_dialog).to have_content("can't be blank")
          end
        end

        context "when taxon with same name already belongs to a parent" do
          it "shows error" do
            visit "/admin/products/just-a-prod"
            click_on "Add new category"

            within new_category_dialog do
              fill_in "Name", with: child_taxon.name
              solidus_select "Apparel", from: "Parent Category"
              click_on "Add Category"
            end

            expect(new_category_dialog)
              .to have_content("must be unique under the same parent Taxon")
          end
        end
      end
    end
  end
end
