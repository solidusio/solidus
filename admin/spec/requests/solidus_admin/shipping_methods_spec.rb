# frozen_string_literal: true

require "spec_helper"
require "solidus_admin/testing_support/shared_examples/crud_resource_requests"

RSpec.describe "SolidusAdmin::ShippingMethodsController", type: :request do
  include_examples "CRUD resource requests", "shipping_method" do
    let(:shipping_category) { create(:shipping_category) }

    let(:resource_class) { Spree::ShippingMethod }
    let(:valid_attributes) do
      {
        name: "Express",
        calculator_type: "Spree::Calculator::Shipping::FlatRate",
        shipping_category_ids: [shipping_category.id]
      }
    end
    let(:invalid_attributes) { {name: ""} }
  end

  it "soft deletes shipping methods" do
    allow_any_instance_of(SolidusAdmin::BaseController).to receive(:spree_current_user).and_return(create(:admin_user))
    shipping_methods = create_list(:shipping_method, 2)

    delete solidus_admin.shipping_methods_path, params: {id: shipping_methods.map(&:id)}

    expect(Spree::ShippingMethod.where(id: shipping_methods)).to be_empty
    expect(Spree::ShippingMethod.with_discarded.where(id: shipping_methods).discarded.count).to eq(2)
  end

  describe "calculators" do
    let(:admin_user) { create(:admin_user) }
    let(:shipping_category) { create(:shipping_category) }
    let(:calculators) { Rails.application.config.spree.calculators.shipping_methods }

    before do
      allow_any_instance_of(SolidusAdmin::BaseController).to receive(:spree_current_user).and_return(admin_user)

      stub_const("CustomShippingCalculator", Class.new(Spree::ShippingCalculator) {
        preference :rate_table_id, :integer, default: 1
      })
      calculators << "CustomShippingCalculator"
    end

    after { calculators.delete("CustomShippingCalculator") }

    it "saves the preferences of a registered custom calculator" do
      post solidus_admin.shipping_methods_path, params: {
        shipping_method: {
          name: "Custom",
          calculator_type: "CustomShippingCalculator",
          shipping_category_ids: [shipping_category.id],
          calculator_attributes: {preferred_rate_table_id: "42"}
        }
      }

      expect(Spree::ShippingMethod.find_by(name: "Custom").calculator.preferred_rate_table_id).to eq(42)
    end

    it "rejects a calculator type that is not registered and keeps the submitted input" do
      expect {
        post solidus_admin.shipping_methods_path, params: {
          shipping_method: {
            name: "Unregistered",
            code: "unregistered",
            calculator_type: "Spree::Calculator::Returns::DefaultRefundAmount",
            shipping_category_ids: [shipping_category.id]
          }
        }
      }.not_to change(Spree::ShippingMethod, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include('value="Unregistered"', 'value="unregistered"')
    end

    it "rejects a calculator type that is not a class" do
      expect {
        post solidus_admin.shipping_methods_path, params: {
          shipping_method: {
            name: "Not a class",
            calculator_type: "NotAClass",
            shipping_category_ids: [shipping_category.id]
          }
        }
      }.not_to change(Spree::ShippingMethod, :count)

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "switches a shipping method to another registered calculator" do
      shipping_method = create(:shipping_method)

      patch solidus_admin.shipping_method_path(shipping_method), params: {
        shipping_method: {
          calculator_type: "Spree::Calculator::Shipping::FlexiRate",
          calculator_attributes: {preferred_first_item: "5", preferred_additional_item: "2"}
        }
      }

      calculator = shipping_method.reload.calculator
      expect(calculator).to be_a(Spree::Calculator::Shipping::FlexiRate)
      expect(calculator.preferred_first_item).to eq(5)
      expect(calculator.preferred_additional_item).to eq(2)
    end

    it "saves nothing when rejecting a calculator type on update" do
      shipping_method = create(:shipping_method, name: "Ground")
      other_category = create(:shipping_category)

      patch solidus_admin.shipping_method_path(shipping_method), params: {
        shipping_method: {
          name: "Renamed",
          calculator_type: "Spree::Order",
          shipping_category_ids: [other_category.id]
        }
      }

      expect(response).to have_http_status(:unprocessable_entity)

      shipping_method.reload
      expect(shipping_method.calculator).to be_a(Spree::Calculator::Shipping::FlatRate)
      expect(shipping_method.name).to eq("Ground")
      expect(shipping_method.shipping_categories).not_to include(other_category)
    end

    context "with an encrypted preference" do
      before do
        stub_const("EncryptedShippingCalculator", Class.new(Spree::ShippingCalculator) {
          preference :api_key, :encrypted_string, encryption_key: "a" * 32
        })
        calculators << "EncryptedShippingCalculator"
      end

      after { calculators.delete("EncryptedShippingCalculator") }

      it "shows the decrypted value and keeps it on save" do
        shipping_method = create(:shipping_method, calculator: EncryptedShippingCalculator.new(preferred_api_key: "secret"))

        get solidus_admin.edit_shipping_method_path(shipping_method)
        expect(response.body).to include('value="secret"')

        patch solidus_admin.shipping_method_path(shipping_method), params: {
          shipping_method: {
            name: "Renamed",
            calculator_type: "EncryptedShippingCalculator",
            calculator_attributes: {preferred_api_key: "secret"}
          }
        }

        expect(shipping_method.reload.calculator.preferred_api_key).to eq("secret")
      end
    end

    context "with a preference type that has no component" do
      before do
        stub_const("ColorShippingCalculator", Class.new(Spree::ShippingCalculator) {
          preference :color, :color

          def self.allowed_admin_form_preference_types = super + [:color]
        })
        calculators << "ColorShippingCalculator"
      end

      after { calculators.delete("ColorShippingCalculator") }

      it "renders an error for that preference instead of failing" do
        get solidus_admin.new_shipping_method_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("cannot be rendered")
      end
    end
  end
end
