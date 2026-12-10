# frozen_string_literal: true

require "spec_helper"

RSpec.describe SolidusAdmin::UI::DetailsList::Component, type: :component do
  it "renders the overview preview" do
    render_preview(:overview)
  end

  it "renders nothing without items" do
    render_inline(described_class.new(items: []))

    expect(page).not_to have_css("ul")
  end

  it "renders an item with empty sub items as a plain row" do
    render_inline(described_class.new(items: [{label: "Adjustments", value: "$0", items: []}]))

    expect(page).to have_css("li", text: "Adjustments")
    expect(page).not_to have_css("details")
    expect(page).to have_css("ul", count: 1)
  end
end
