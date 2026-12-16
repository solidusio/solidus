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

  describe "storefront link", :js do
    let!(:product) { create(:product, name: "Just a product", slug: "just-a-prod") }

    context "with a single store" do
      it "links to the product on the current host" do
        visit "/admin/products/just-a-prod"

        expect(page).to have_link("View online", href: "/products/just-a-prod")
      end
    end

    context "with multiple stores" do
      before do
        create(:store, name: "US Store", url: "us.example.com", default: true)
        create(:store, name: "EU Store", url: "https://eu.example.com/")
      end

      it "offers a link for each store" do
        visit "/admin/products/just-a-prod"

        expect(page).not_to have_link("View online")
        find("summary", text: "View online").click

        expect(page).to have_link("US Store", href: "https://us.example.com/products/just-a-prod")
        expect(page).to have_link("EU Store", href: "https://eu.example.com/products/just-a-prod")
        expect(page).to be_axe_clean
      end

      it "uses the configured storefront path" do
        allow(SolidusAdmin::Config).to receive(:storefront_product_path) { "/p/#{_1.slug}" }

        visit "/admin/products/just-a-prod"
        find("summary", text: "View online").click

        expect(page).to have_link("US Store", href: "https://us.example.com/p/just-a-prod")
      end
    end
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

      # Resolves flakiness in CI runs related to the test continuing before
      # the select element options have completed loading.
      expect(page).to have_no_css(".loading")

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
      let(:scope) { panel(title: "Options") }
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

      expect(specifications_panel).to have_content("Color:Red")
      expect(specifications_panel).to have_content("Washing Instructions:Max 30°")
      expect(specifications_panel).not_to have_content("General")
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
