# frozen_string_literal: true

require "spec_helper"

describe "Order", :js, type: :feature do
  before do
    allow(SolidusAdmin::Config).to receive(:enable_alpha_features?) { true }
    sign_in create(:admin_user, email: "admin@example.com")
  end

  it "allows detaching a customer from an order" do
    order = create(:order, number: "R123456789", user: create(:user))

    visit "/admin/orders/R123456789"

    open_customer_menu
    click_on "Remove customer"

    expect(page).to have_content("Customer was removed successfully")
    open_customer_menu
    expect(page).not_to have_content("Remove customer")
    expect(order.reload.user).to be_nil
    expect(page).to be_axe_clean
  end

  it "allows changing the order email" do
    create(:order, number: "R123456789", total: 19.99)

    visit "/admin/orders/R123456789/edit"

    expect(page).to have_content("Order R123456789")
    open_customer_menu
    click_on "Edit order email"
    within("dialog") do
      fill_in "Customer Email", with: "a@b.c"
      click_on "Save"
    end
    expect(page).to have_content("Order was updated successfully")
    expect(page).to have_content("Order contact email a@b.c", normalize_ws: true)
    expect(page).to be_axe_clean
  end

  it "allows setting and changing the addresses" do
    create(:order, number: "R123456789", total: 19.99)
    create(:state, name: "Ontario", country: create(:country, iso: "CA"))
    create(:state, name: "Bahia", country: create(:country, iso: "BR"))

    visit "/admin/orders/R123456789/edit"

    expect(page).to have_content("Order R123456789")
    open_customer_menu
    click_on "Edit billing address"
    expect(page).to have_css("dialog", wait: 5)

    within("dialog") do
      fill_in "Name", with: "John Doe"
      fill_in "Street Address", with: "1 John Doe Street"
      fill_in "Street Address (cont'd)", with: "Apartment 2"
      fill_in "City", with: "John Doe City"
      fill_in "Zip Code", with: "12345"
      fill_in "Phone", with: "555-555-5555"
      solidus_select "Canada", from: "Country"
      solidus_select "Ontario", from: "State"
      click_on "Save"
    end

    expect(page).to have_content("The address has been successfully updated.")
    expect(page).to have_content("John Doe")
    expect(page).to have_content("1 John Doe Street")
    expect(page).to have_content("Apartment 2")
    expect(page).to have_content("John Doe City")
    expect(page).to have_content("12345")
    expect(page).to have_content("Canada")
    expect(page).to have_content("Ontario")
    expect(page).to have_content("555-555-5555")

    open_customer_menu
    click_on "Edit shipping address"
    expect(page).to have_css("dialog", wait: 5)

    within("dialog") do
      fill_in "Name", with: "Jane Doe"
      fill_in "Street Address", with: "1 Jane Doe Street"
      fill_in "Street Address (cont'd)", with: "Apartment 3"
      fill_in "City", with: "Jane Doe City"
      fill_in "Zip Code", with: "54321"
      fill_in "Phone", with: "555-555-5555"
      solidus_select "Brazil", from: "Country"
      solidus_select "Bahia", from: "State"
      click_on "Save"
    end

    expect(page).to have_content("The address has been successfully updated.")
    expect(page).to have_content("Jane Doe")
    expect(page).to have_content("1 Jane Doe Street")
    expect(page).to have_content("Apartment 3")
    expect(page).to have_content("Jane Doe City")
    expect(page).to have_content("54321")
    expect(page).to have_content("Brazil")
    expect(page).to have_content("Bahia")
    expect(page).to have_content("555-555-5555")
  end

  context "in cart state" do
    it "allows managing the cart" do
      create(:product, name: "Just a product", slug: "just-a-prod", price: 19.99)
      create(:product, name: "Just another product", slug: "just-another-prod", price: 29.99)
      create(:order, number: "R123456789", total: 19.99, state: "cart")

      visit "/admin/orders/R123456789/edit"
      expect(page).to have_current_path("/admin/orders/R123456789")

      expect(page).to have_content("Order R123456789")

      search_field = find("[data-#{SolidusAdmin::UI::Forms::Search::Component.stimulus_id}-target='searchField']")
      search_field.set "another"

      expect(page).not_to have_content("Just a product")
      expect(page).to have_content("Just another product")

      expect(Spree::Order.last.line_items.count).to eq(0)

      find("[aria-selected]", text: "Just another product").click
      expect(page).to have_content("Variant added to cart successfully", wait: 5)

      expect(Spree::Order.last.line_items.count).to eq(1)
      expect(Spree::Order.last.line_items.last.quantity).to eq(1)

      fill_in "line_item[quantity]", with: 4
      expect(page).to have_content("Quantity updated successfully", wait: 5)

      expect(Spree::Order.last.line_items.last.quantity).to eq(4)

      accept_turbo_confirm("Are you sure?") { click_on "Delete" }
      expect(page).to have_content("Line item removed successfully", wait: 5)

      expect(Spree::Order.last.line_items.count).to eq(0)
      expect(page).to be_axe_clean
    end
  end

  describe "payments panel" do
    it "shows the order payment state and each payment" do
      order = create(:order_ready_to_ship, number: "R123456789")
      payment = order.payments.first
      invalid = create(:payment, order:, amount: 12.34, state: "invalid", response_code: "00000",
        payment_method: create(:check_payment_method), source: nil)

      visit "/admin/orders/R123456789"

      within(panel(title: "Payments")) do
        expect(page).to have_content("Payments Paid", normalize_ws: true)
        expect(page).to have_content(
          "#{payment.number} Completed #{I18n.l(payment.updated_at, format: :short)} " \
          "Credit Card #{payment.response_code} #{payment.display_amount}",
          normalize_ws: true
        )
        expect(page).to have_content(
          "Invalid #{I18n.l(invalid.updated_at, format: :short)} Check 00000 $12.34",
          normalize_ws: true
        )
      end
      expect(page).to be_axe_clean
    end

    it "shows a message when there are no payments" do
      create(:order, number: "R123456789")

      visit "/admin/orders/R123456789"

      expect(page).to have_content("No Payments found")
    end
  end

  describe "summary panel" do
    shared_examples_for "summary panel" do
      let!(:order) { create(:order_with_line_items, number: "R123456789", currency:) }
      let(:currency) { "USD" }
      let(:line_item) { order.line_items.first }
      let(:shipment) { order.shipments.first }

      let!(:adjustments) do
        [
          [line_item, 3.99, "Line Item Fee"],
          [line_item, -2, "Spring Promo"],
          [shipment, 0.75, "Shipment Fee"]
        ].map { |adjustable, amount, label|
          create(:adjustment, order:, adjustable:, amount:, label:, source: nil)
        }.tap { order.recalculate }
      end

      it "displays order summary correctly" do
        visit "/admin/orders/R123456789"

        expect(page).to have_content("Summary")
        expect(page).to have_content(/Subtotal\s#{Regexp.escape(order.display_item_total.to_s)}/)
        expect(page).to have_content(/Taxes\s#{Regexp.escape(order.display_additional_tax_total.to_s)}/)
        expect(page).to have_content(/Shipping\s#{Regexp.escape(order.display_shipment_total.to_s)}/)
        expect(page).to have_content(/Add Promo Code\s#{Regexp.escape(order.display_promo_total.to_s)}/)
        expect(page).to have_content(/Adjustments\s#{Regexp.escape(order.display_adjustment_total.to_s)}/)
        expect(page).to have_content(/Total\s#{Regexp.escape(order.display_total.to_s)}/)

        expect(page).not_to have_content("Line Item Fee")
        find("summary", text: "Adjustments").click
        expect(page).to have_content(/Line item\s#{money(1.99)}\sShipment\s#{money(0.75)}/)
        expect(page).not_to have_content("Line Item Fee")

        find("summary", text: "Line item").click
        find("summary", text: "Shipment").click

        within("details", text: "Adjustments") do
          expect(page).to have_content(
            /Line item\s#{money(1.99)}\sLine Item Fee\s#{money(3.99)}\sSpring Promo\s-#{money(2)}/
          )
          expect(page).to have_content(/Shipment\s#{money(0.75)}\sShipment Fee\s#{money(0.75)}/)
        end
        expect(page).to be_axe_clean
      end

      def money(amount)
        Regexp.escape(Spree::Money.new(amount, currency:).to_s)
      end
    end

    include_examples "summary panel"

    context "with different currency" do
      include_examples "summary panel" do
        let(:currency) { "EUR" }
      end
    end
  end

  describe "shipments panel" do
    it "shows a message when there are no shipments" do
      create(:order, number: "R123456789")

      visit "/admin/orders/R123456789"

      within(panel(title: "Shipments")) do
        expect(page).to have_content("No shipments for this order")
      end
    end

    it "shows each shipment with its products, shipping method and tracking number" do
      order = create(:order_ready_to_ship, number: "R123456789", line_items_count: 2)
      shipment = order.shipments.first
      shipment.update!(number: "H123456789", tracking: "TRACK123")
      second_shipment = create(:shipment, order:, number: "H987654321", tracking: nil)

      visit "/admin/orders/R123456789"

      within(panel(title: "Shipments")) do
        within(shipment_panel("H123456789")) do
          order.line_items.each do |line_item|
            expect(page).to have_content(line_item.variant.name)
            expect(page).to have_content(line_item.variant.sku)
          end
          expect(page).to have_field("Shipping method", readonly: true,
            with: "#{shipment.shipping_method.name} - #{shipment.display_cost}")
          expect(page).to have_field("Tracking number", readonly: true, with: "TRACK123")
        end

        within(shipment_panel("H987654321")) do
          expect(page).to have_content(second_shipment.stock_location.name)
          expect(page).to have_field("Tracking number", readonly: true, with: "")
        end
      end
      expect(page).to be_axe_clean
    end
  end

  private

  def shipment_panel(number)
    find("h3", text: number).find(:xpath, "../..")
  end

  def open_customer_menu
    find("summary[title='More']").click
  end
end
