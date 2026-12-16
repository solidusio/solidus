# frozen_string_literal: true

require "spec_helper"

describe "Orders", type: :feature do
  before { sign_in create(:admin_user, email: "admin@example.com") }

  it "lists orders", :js do
    create(:order, number: "R123456789", total: 19.99)

    visit "/admin/orders"
    click_on "In Progress"

    expect(page).to have_content("admin@example.com")
    expect(page).to have_content("R123456789")
    expect(page).to have_content("$19.99")
    expect(page).to be_axe_clean
  end

  context "with processing payments" do
    let!(:processing_order) { create(:completed_order_with_totals) }
    let!(:pending_order) { create(:completed_order_with_pending_payment) }

    before do
      create(:payment, order: processing_order, amount: 5, state: "processing")
      create(:payment, order: processing_order, amount: 5, state: "pending")
    end

    it "distinguishes processing payments from other balance due orders" do
      visit solidus_admin.orders_path

      within("tr", text: processing_order.number) do
        expect(page).to have_content("Processing")
        expect(page).not_to have_content("Balance due")
      end
      within("tr", text: pending_order.number) do
        expect(page).not_to have_content("Processing")
        expect(page).to have_content("Balance due")
      end
    end

    it "removes the processing badge when the payment completes" do
      processing_order.payments.processing.each(&:complete!)

      visit solidus_admin.orders_path

      within("tr", text: processing_order.number) do
        expect(page).not_to have_content("Processing")
        expect(page).to have_content("Balance due")
      end
    end

    it "keeps checkbox labels unambiguous for shared payment state names", :js do
      create(:payment, order: processing_order, amount: 5, state: "failed")

      visit solidus_admin.orders_path
      click_on "Filter"

      failed_labels = page.all("label", text: "Failed", exact_text: true, visible: :all)
      expect(failed_labels.map { |label| label[:for] }.uniq.size).to eq(2)

      within("div[role='search']") do
        find("summary", text: "Payment State", exact_text: true).click
        within(find("summary", text: "Payment State", exact_text: true).find(:xpath, "..")) do
          find("label", text: "Failed", exact_text: true).click
        end
      end

      expect(page).to have_content(processing_order.number)
      expect(page).not_to have_content(pending_order.number)
    end

    it "filters by the payment record's state", :js do
      visit solidus_admin.orders_path
      click_on "Filter"

      within("div[role='search']") do
        find("summary", text: "Payment State", exact_text: true).click
        find("label", text: "Processing", exact_text: true).click
      end

      expect(page).to have_content(processing_order.number)
      expect(page).not_to have_content(pending_order.number)
    end
  end

  context "with different currency" do
    before do
      stub_spree_preferences(currency: "EUR")
    end

    it "displays correct currency" do
      create(:order, total: 19.99)
      visit "/admin/orders"
      click_on "In Progress"

      expect(page).to have_content("€19.99")
    end
  end

  context "with multiple stores", :js do
    let!(:order_in_default_store) { create :order }
    let(:another_store) { create :store, name: "Another Store" }
    let!(:order_in_another_store) { create :order, store: another_store }

    it "can filter orders by store" do
      visit solidus_admin.orders_path

      click_on "In Progress"

      expect(page).to have_content(order_in_default_store.number)
      expect(page).to have_content(order_in_another_store.number)

      click_on "Filter"

      within("div[role='search']") do
        find("details", text: "Store").click
        expect(page).to have_content("Another Store")

        find("label", text: "Another Store").click
      end

      expect(page).to have_content(order_in_another_store.number)
      expect(page).to_not have_content(order_in_default_store.number)
    end
  end
end
