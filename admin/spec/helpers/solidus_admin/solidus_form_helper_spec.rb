# frozen_string_literal: true

require "spec_helper"

RSpec.describe SolidusAdmin::SolidusFormHelper, :helper do
  describe "#solidus_form_for" do
    it "renders form" do
      result = helper.solidus_form_for(Spree::Product.new, url: "/products") {}
      expect(result).to include("<form")
    end

    it "renders a complete, empty form when no block is given" do
      product = create(:product)
      result = helper.solidus_form_for(product, url: "/products/1", html: {id: "outer"})
      form = Nokogiri::HTML.fragment(result).at_css("form#outer")

      expect(result).to end_with("</form>")
      expect(form.at_css("input[name=_method][value=patch]")).to be_present
    end
  end
end
