# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Roles restricted to some records", type: :request do
  let(:admin_user) { create(:user, spree_roles: [create(:role, name: "restricted")]) }

  before do
    allow(SolidusAdmin::Config).to receive(:enable_alpha_features?).and_return(true)
    allow_any_instance_of(SolidusAdmin::BaseController).to receive(:spree_current_user).and_return(admin_user)
  end

  after { Spree::Config.roles.roles.delete("restricted") }

  def restrict_to(&rules)
    permission_set = stub_const("RestrictedPermissions", Class.new(Spree::PermissionSets::Base) {
      define_method(:activate!, &rules)
    })
    Spree::Config.roles.assign_permissions "restricted", [permission_set]
  end

  # Every user can read products and taxonomies through the default role, so
  # only changes to them can be restricted.
  describe "products" do
    let!(:managed_product) { create(:product, name: "Managed Product") }
    let!(:other_product) { create(:product, name: "Other Product") }

    before do
      managed_id = managed_product.id
      restrict_to { can :manage, Spree::Product, id: managed_id }
    end

    it "allows showing and updating the managed product" do
      get solidus_admin.product_path(managed_product)
      expect(response).to have_http_status(:ok)

      patch solidus_admin.product_path(managed_product), params: {product: {name: "Renamed"}}
      expect(managed_product.reload.name).to eq("Renamed")
    end

    it "forbids updating another product" do
      patch solidus_admin.product_path(other_product), params: {product: {name: "Renamed"}}

      expect(response).to have_http_status(:forbidden)
      expect(other_product.reload.name).to eq("Other Product")
    end

    it "forbids deleting, discontinuing and activating another product" do
      other_product.update!(discontinue_on: 1.day.ago)

      delete solidus_admin.products_path, params: {id: [managed_product.id, other_product.id]}
      expect(response).to have_http_status(:forbidden)

      put solidus_admin.discontinue_products_path, params: {id: [managed_product.id, other_product.id]}
      expect(response).to have_http_status(:forbidden)

      put solidus_admin.activate_products_path, params: {id: [other_product.id]}
      expect(response).to have_http_status(:forbidden)

      expect(managed_product.reload).to have_attributes(deleted_at: nil, discontinue_on: nil)
      expect(other_product.reload).to have_attributes(deleted_at: nil, discontinue_on: be_present)
    end
  end

  describe "users" do
    let!(:managed_user) { create(:user, email: "managed@example.com") }
    let!(:other_user) { create(:user, email: "other@example.com") }

    before do
      managed_id = managed_user.id
      restrict_to { can :manage, Spree.user_class, id: managed_id }
    end

    it "lists only the managed user" do
      get solidus_admin.users_path

      expect(response.body).to include("managed@example.com")
      expect(response.body).not_to include("other@example.com")
    end

    it "forbids viewing another user" do
      get solidus_admin.edit_user_path(other_user)
      expect(response).to have_http_status(:forbidden)

      get solidus_admin.orders_user_path(other_user)
      expect(response).to have_http_status(:forbidden)
    end

    it "forbids deleting another user" do
      delete solidus_admin.users_path, params: {id: [other_user.id]}

      expect(response).to have_http_status(:forbidden)
      expect(Spree.user_class.exists?(other_user.id)).to be true
    end
  end

  describe "orders" do
    let!(:managed_order) { create(:completed_order_with_totals, number: "R-MANAGED") }
    let!(:other_order) { create(:completed_order_with_totals, number: "R-OTHER") }
    let!(:other_adjustment) { create(:adjustment, order: other_order, adjustable: other_order) }

    before do
      managed_id = managed_order.id
      restrict_to do
        can :manage, Spree::Order, id: managed_id
        can :manage, Spree::Adjustment, order_id: managed_id
      end
    end

    it "lists only the managed order" do
      get solidus_admin.orders_path

      expect(response.body).to include("R-MANAGED")
      expect(response.body).not_to include("R-OTHER")
    end

    it "forbids removing the customer from another order" do
      delete solidus_admin.order_customer_path(other_order)

      expect(response).to have_http_status(:forbidden)
      expect(other_order.reload.user).to be_present
    end

    it "forbids listing the adjustments of another order" do
      get solidus_admin.order_adjustments_path(other_order)

      expect(response).to have_http_status(:forbidden)
    end

    it "forbids locking and deleting the adjustments of another order" do
      put solidus_admin.lock_order_adjustments_path(other_order), params: {id: [other_adjustment.id]}
      expect(response).to have_http_status(:forbidden)

      delete solidus_admin.order_adjustments_path(other_order), params: {id: [other_adjustment.id]}
      expect(response).to have_http_status(:forbidden)

      expect(other_adjustment.reload).not_to be_finalized
    end
  end

  describe "adjustments" do
    let!(:order) { create(:completed_order_with_totals) }
    let!(:managed_adjustment) { create(:adjustment, order:, adjustable: order, label: "Managed Adjustment") }
    let!(:other_adjustment) { create(:adjustment, order:, adjustable: order, label: "Other Adjustment") }

    before do
      managed_id = managed_adjustment.id
      restrict_to do
        can :manage, Spree::Order
        can :manage, Spree::Adjustment, id: managed_id
      end
    end

    it "lists only the managed adjustment" do
      get solidus_admin.order_adjustments_path(order)

      expect(response.body).to include("Managed Adjustment")
      expect(response.body).not_to include("Other Adjustment")
    end

    it "forbids deleting another adjustment" do
      delete solidus_admin.order_adjustments_path(order), params: {id: [managed_adjustment.id, other_adjustment.id]}

      expect(response).to have_http_status(:forbidden)
      expect(order.all_adjustments.count).to eq(2)
    end
  end

  describe "rules defined with a block" do
    let!(:store) { create(:store, name: "Block Store") }

    before do
      restrict_to { can(:manage, Spree::Store) { true } }
    end

    it "lists the records without scoping them" do
      get solidus_admin.stores_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Block Store")
    end
  end

  describe "shipping methods" do
    let!(:managed_method) { create(:shipping_method, name: "Managed Method") }
    let!(:other_method) { create(:shipping_method, name: "Other Method") }

    before do
      managed_id = managed_method.id
      restrict_to { can :manage, Spree::ShippingMethod, id: managed_id }
    end

    it "lists only the managed shipping method" do
      get solidus_admin.shipping_methods_path

      expect(response.body).to include("Managed Method")
      expect(response.body).not_to include("Other Method")
    end

    it "forbids deleting another shipping method" do
      delete solidus_admin.shipping_methods_path, params: {id: [other_method.id]}

      expect(response).to have_http_status(:forbidden)
      expect(other_method.reload.deleted_at).to be_nil
    end
  end

  describe "taxonomies" do
    let!(:managed_taxonomy) { create(:taxonomy, name: "Managed Taxonomy") }
    let!(:other_taxonomy) { create(:taxonomy, name: "Other Taxonomy") }

    before do
      managed_id = managed_taxonomy.id
      restrict_to { can :manage, Spree::Taxonomy, id: managed_id }
    end

    it "forbids deleting another taxonomy" do
      expect {
        delete solidus_admin.taxonomies_path, params: {id: [other_taxonomy.id]}
      }.not_to change(Spree::Taxonomy, :count)

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "product categories" do
    let!(:managed_product) { create(:product) }
    let!(:other_product) { create(:product) }
    let!(:taxon) { create(:taxon) }

    before do
      managed_id = managed_product.id
      restrict_to { can :manage, Spree::Classification, product_id: managed_id }
    end

    it "allows adding a category to the managed product" do
      expect {
        post solidus_admin.product_taxons_path(managed_product), params: {taxon: {name: "New", parent_id: taxon.id}}
      }.to change(managed_product.taxons, :count).by(1)
    end

    it "forbids adding a category to another product" do
      expect {
        post solidus_admin.product_taxons_path(other_product), params: {taxon: {name: "New", parent_id: taxon.id}}
      }.not_to change(Spree::Taxon, :count)

      expect(response).to have_http_status(:forbidden)
    end
  end
end
