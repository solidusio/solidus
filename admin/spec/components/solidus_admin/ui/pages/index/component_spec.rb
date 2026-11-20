# frozen_string_literal: true

require "spec_helper"

RSpec.describe SolidusAdmin::UI::Pages::Index::Component, type: :component do
  it "renders the overview preview" do
    render_preview(:overview)
  end

  describe "#sortable_handle_column" do
    subject { described_class.new(page: double).sortable_handle_column }

    it "outputs a column-shaped hash to be used to build a sortable handle column" do
      expect(subject.keys).to contain_exactly(:header, :data, :col)
    end

    it "takes one unused data argument in the data proc" do
      expect(subject[:data]).to be_a Proc
      expect(subject[:data].parameters).to contain_exactly([:req, :_])
    end
  end
end
