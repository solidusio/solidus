# frozen_string_literal: true

require "spec_helper"

RSpec.describe SolidusAdmin::UI::ResourceTable::Component, type: :component do
  it "renders the overview preview" do
    render_preview(:overview)
  end

  it "renders the embedded preview" do
    render_preview(:embedded)
  end

  describe "pagination" do
    let(:component_class) do
      Class.new(described_class) do
        def self.name = "SolidusAdmin::MyResourceTable::Component"

        def model_class = Spree::Order

        def columns = [:number]
      end
    end

    before { create_list(:order, 3) }

    it "paginates the given page of records" do
      with_request_url "/admin/orders" do
        component = component_class.new(page: Spree::Order.order(:id).page(2).per(1))
        render_inline(component)

        expect(component.rows).to eq([Spree::Order.order(:id).second])
        expect(component.prev_page_path).to eq("/admin/orders?page=1")
        expect(component.next_page_path).to eq("/admin/orders?page=3")
      end
    end

    it "does not paginate without a page" do
      orders = Spree::Order.all
      component = component_class.new(orders)

      expect(component.rows).to eq(orders)
      expect(component.prev_page_path).to be_nil
      expect(component.next_page_path).to be_nil
    end
  end

  describe "#sortable_handle_column" do
    subject { described_class.new.sortable_handle_column }

    it "outputs a column-shaped hash to be used to build a sortable handle column" do
      expect(subject.keys).to contain_exactly(:header, :data, :col)
    end

    it "takes one unused data argument in the data proc" do
      expect(subject[:data]).to be_a Proc
      expect(subject[:data].parameters).to contain_exactly([:req, :_])
    end
  end
end
