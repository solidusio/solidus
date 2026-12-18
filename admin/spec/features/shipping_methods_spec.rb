# frozen_string_literal: true

require "spec_helper"

describe "Shipping Methods", type: :feature do
  before { sign_in create(:admin_user, email: "admin@example.com") }

  it "lists shipping methods and allows deleting them", :js do
    create(:shipping_method, name: "FAAAST")

    visit "/admin/shipping_methods"
    expect(page).to have_content("FAAAST")
    expect(page).to be_axe_clean

    select_row("FAAAST")
    click_on "Delete"

    expect(page).to have_content("Shipping methods were successfully removed.")
    expect(page).not_to have_content("FAAAST")
    expect(Spree::ShippingMethod.count).to eq(0)
    expect(page).to be_axe_clean
  end

  it "shows the link for creating a new shipping method" do
    visit "/admin/shipping_methods"

    expect(page).to have_content("Add new")
    expect(page).to have_selector(:css, 'a[href="/admin/shipping_methods/new"]')
  end

  context "when creating a new shipping method" do
    before do
      create(:shipping_category, name: "Default")

      visit "/admin/shipping_methods/new"
    end

    it "creates the shipping method", :js do
      fill_in "Name", with: "Super Saver"
      fill_in "Code", with: "super-saver"
      fill_in "Carrier", with: "CarrierX"
      fill_in "Tracking URL", with: "https://track.example.com/:tracking"

      check "Available to all stock locations"
      check "Available to users"
      solidus_select "Default", from: "Shipping Categories"

      click_on "Save"

      expect(page).to have_content("Shipping method was successfully created.")
      expect(Spree::ShippingMethod.find_by(name: "Super Saver")).to be_present
    end

    it "saves the preferences of the selected calculator", :js do
      fill_in "Name", with: "Flat Shipping"
      solidus_select "Default", from: "Shipping Categories"
      solidus_select "Flat Rate", from: "Calculator"
      fill_in "Preferred amount", with: "12.5"

      click_on "Save"

      expect(page).to have_content("Shipping method was successfully created.")

      calculator = Spree::ShippingMethod.find_by(name: "Flat Shipping").calculator
      expect(calculator).to be_a(Spree::Calculator::Shipping::FlatRate)
      expect(calculator.preferred_amount).to eq(12.5)
    end
  end

  context "when editing an existing shipping method" do
    let!(:shipping_method) { create(:shipping_method, name: "Old Name") }

    before { visit solidus_admin.edit_shipping_method_path(shipping_method) }

    it "updates the shipping method", :js do
      fill_in "Name", with: "New Name"
      click_on "Save"

      expect(page).to have_content("Shipping method was successfully updated.")
      expect(page).to have_content("New Name")
    end
  end

  context "when editing a shipping method with a calculator that is not registered" do
    let!(:shipping_method) do
      create(:shipping_method, name: "Legacy", calculator: Spree::Calculator::FlatRate.new(preferred_amount: 7))
    end

    it "shows an error instead of the calculator fields and keeps the calculator on save", :js do
      visit solidus_admin.edit_shipping_method_path(shipping_method)

      expect(page).to have_content("Calculator not available")
      expect(page).to have_content("Spree::Calculator::FlatRate")
      expect(page).not_to have_css("[name='shipping_method[calculator_type]']", visible: :all)

      fill_in "Name", with: "Legacy Renamed"
      click_on "Save"

      expect(page).to have_content("Shipping method was successfully updated.")

      shipping_method.reload
      expect(shipping_method.calculator).to be_a(Spree::Calculator::FlatRate)
      expect(shipping_method.calculator.preferred_amount).to eq(7)
    end
  end

  context "when editing a shipping method with a discarded tax category" do
    let(:tax_category) { create(:tax_category, name: "Old Shipping Tax") }
    let!(:shipping_method) { create(:shipping_method, name: "Ground", tax_category:) }

    before { tax_category.discard }

    it "keeps the tax category when the shipping method is saved", :js do
      visit solidus_admin.edit_shipping_method_path(shipping_method)

      fill_in "Name", with: "Ground Renamed"
      click_on "Save"

      expect(page).to have_content("Shipping method was successfully updated.")
      expect(shipping_method.reload.tax_category_id).to eq(tax_category.id)
    end
  end
end
