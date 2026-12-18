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

    it "raises when another solidus_form_for is rendered inside it" do
      expect {
        helper.solidus_form_for(Spree::Product.new, url: "/outer") do
          helper.solidus_form_for(Spree::Product.new, url: "/inner") {}
        end
      }.to raise_error(SolidusAdmin::SolidusFormHelper::NestedFormError)
    end

    it "raises when a form_with block is rendered inside it" do
      expect {
        helper.solidus_form_for(Spree::Product.new, url: "/outer") do
          helper.form_with(url: "/inner") {}
        end
      }.to raise_error(SolidusAdmin::SolidusFormHelper::NestedFormError)
    end

    it "raises when a blockless form_tag is rendered inside it" do
      expect {
        helper.solidus_form_for(Spree::Product.new, url: "/outer") do
          helper.form_tag("/inner")
        end
      }.to raise_error(SolidusAdmin::SolidusFormHelper::NestedFormError)
    end

    it "raises when a button_to is rendered inside it" do
      expect {
        helper.solidus_form_for(Spree::Product.new, url: "/outer") do
          helper.button_to("Delete", "/inner", method: :delete)
        end
      }.to raise_error(SolidusAdmin::SolidusFormHelper::NestedFormError)
    end

    it "raises when a component inside it renders a form" do
      stub_const("NestedFormComponent", Class.new(SolidusAdmin::BaseComponent) {
        def call = form_with(url: "/inner") {}
      })

      expect {
        helper.solidus_form_for(Spree::Product.new, url: "/outer") do
          helper.render(NestedFormComponent.new)
        end
      }.to raise_error(SolidusAdmin::SolidusFormHelper::NestedFormError)
    end

    it "allows forms after it has closed" do
      helper.solidus_form_for(Spree::Product.new, url: "/outer") {}

      expect(helper.form_with(url: "/sibling") {}).to include("<form")
    end

    it "allows forms after a nested form error" do
      begin
        helper.solidus_form_for(Spree::Product.new, url: "/outer") do
          helper.form_with(url: "/inner") {}
        end
      rescue SolidusAdmin::SolidusFormHelper::NestedFormError
      end

      expect(helper.form_with(url: "/sibling") {}).to include("<form")
    end
  end

  describe "#form_for" do
    it "renders form" do
      result = helper.form_for(Spree::Product.new, url: "/products") { |f| f.text_field(:name) }
      expect(result).to include("<form").and include("product[name]")
    end

    it "raises when a form is rendered inside it" do
      expect {
        helper.form_for(Spree::Product.new, url: "/outer") do
          helper.form_with(url: "/inner") {}
        end
      }.to raise_error(SolidusAdmin::SolidusFormHelper::NestedFormError)
    end

    it "raises when another form_for is rendered inside it" do
      expect {
        helper.form_for(Spree::Product.new, url: "/outer") do
          helper.form_for(Spree::Product.new, url: "/inner") {}
        end
      }.to raise_error(SolidusAdmin::SolidusFormHelper::NestedFormError)
    end

    it "allows forms after it has closed" do
      helper.form_for(Spree::Product.new, url: "/outer") {}

      expect(helper.form_with(url: "/sibling") {}).to include("<form")
    end
  end
end
