# frozen_string_literal: true

require "spec_helper"

RSpec.describe SolidusAdmin::UI::Table::Component, type: :component do
  it "renders a simple table" do
    render_preview(:overview)
  end

  describe "summary" do
    let(:data) do
      {
        class: Spree::Product,
        rows: [Spree::Product.new(id: 1, name: "Shirt")],
        columns: [{header: :name, data: :name}]
      }
    end

    it "visually hides the column headers and shows the summary instead" do
      render_inline(described_class.new(id: "table", data:, summary: "Showing 1 product"))

      expect(page).to have_css("th span.sr-only", text: "Name")
      expect(page).to have_css("th [aria-hidden='true']", text: "Showing 1 product")
      expect(page).to have_css("caption.sr-only", text: "Showing 1 product")
    end

    it "shows the column headers without a summary" do
      render_inline(described_class.new(id: "table", data:))

      expect(page).to have_css("th", text: "Name")
      expect(page).to have_no_css("th span.sr-only")
      expect(page).to have_no_css("caption")
    end
  end
end
