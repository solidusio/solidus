# frozen_string_literal: true

require "spec_helper"

RSpec.describe "SolidusAdmin::UsersController", type: :request do
  let(:admin_user) { create(:admin_user) }
  let(:user) { create(:user_with_addresses) }
  let(:address) { create(:address) }

  let(:valid_address_params) do
    {
      user: {
        bill_address_attributes: {
          name: address.name,
          address1: address.address1,
          address2: address.address2,
          city: address.city,
          zipcode: address.zipcode,
          state_id: address.state_id,
          country_id: address.country_id,
          phone: address.phone
        }
      }
    }
  end

  # Invalid due to missing "name" field.
  let(:invalid_address_params) do
    {
      user: {
        bill_address_attributes: {
          address1: address.address1,
          address2: address.address2,
          city: address.city,
          zipcode: address.zipcode,
          state_id: address.state_id,
          country_id: address.country_id,
          phone: address.phone
        }
      }
    }
  end

  before do
    allow_any_instance_of(SolidusAdmin::BaseController).to receive(:spree_current_user).and_return(admin_user)
  end

  describe "GET /index" do
    it "renders the index template with a 200 OK status" do
      get solidus_admin.users_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET /edit" do
    it "renders the edit template with a 200 OK status" do
      get solidus_admin.edit_user_path(user)
      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET /orders" do
    let!(:order) { create(:order, user: user) }

    it "renders the orders template and displays the user's orders" do
      get solidus_admin.orders_user_path(user)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(order.number)
    end

    it "does not display other orders when the search combines conditions with OR" do
      other_order = create(:order)

      get solidus_admin.orders_user_path(user), params: {q: {m: "or", id_gt: 0}}

      expect(response.body).to include(order.number)
      expect(response.body).not_to include(other_order.number)
    end
  end

  describe "GET /items" do
    let!(:order) { create(:order_with_line_items, user: user) }

    it "renders the items template and displays the user's purchased items" do
      get solidus_admin.items_user_path(user)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(order.number)
    end

    it "does not display items of other orders when the search combines conditions with OR" do
      other_order = create(:order_with_line_items)

      get solidus_admin.items_user_path(user), params: {q: {m: "or", id_gt: 0}}

      expect(response.body).to include(order.number)
      expect(response.body).not_to include(other_order.number)
    end
  end

  describe "DELETE /destroy" do
    it "deletes the user and redirects to the index page with a 303 See Other status" do
      # Ensure the user exists prior to deletion
      user

      expect {
        delete solidus_admin.user_path(user)
      }.to change(Spree.user_class, :count).by(-1)

      expect(response).to redirect_to(solidus_admin.users_path)
      expect(response).to have_http_status(:see_other)
    end

    it "displays a success flash message after deletion" do
      delete solidus_admin.user_path(user)
      follow_redirect!
      expect(response.body).to include("Users were successfully removed.")
    end
  end

  describe "GET /addresses" do
    it "renders the addresses template with a 200 OK status" do
      get solidus_admin.addresses_user_path(user)
      expect(response).to have_http_status(:ok)
    end
  end

  describe "PUT /update_addresses" do
    context "with valid address parameters" do
      it "updates the user's address and redirects with a success message" do
        put solidus_admin.update_addresses_user_path(user), params: valid_address_params
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Address has been successfully updated.")
      end
    end

    context "with invalid address parameters" do
      it "does not update the user's address and renders the addresses component with errors" do
        put solidus_admin.update_addresses_user_path(user), params: invalid_address_params
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe "search functionality" do
    before do
      create(:user, email: "test@example.com")
      create(:user, email: "another@example.com")
    end

    it "filters users based on search parameters" do
      get solidus_admin.users_path, params: {q: {email_cont: "test"}}
      expect(response.body).to include("test@example.com")
      expect(response.body).not_to include("another@example.com")
    end
  end

  describe "PATCH /update" do
    it "replaces the user's roles" do
      old_role = create(:role, name: "old")
      new_role = create(:role, name: "new")
      user.update!(spree_roles: [old_role])

      patch solidus_admin.user_path(user), params: {user: {spree_role_ids: ["", new_role.id]}}

      expect(user.reload.spree_roles).to eq([new_role])
    end
  end

  context "as a user manager" do
    let(:admin_user) { create(:user, spree_roles: [create(:role, name: "user_manager")]) }
    let(:staff_role) { create(:role, name: "staff") }
    let(:staff_user) { create(:user_with_addresses, email: "staff@example.com", spree_roles: [staff_role]) }

    before do
      Spree::Config.roles.assign_permissions "user_manager", ["Spree::PermissionSets::UserManagement"]
    end

    after { Spree::Config.roles.roles.delete("user_manager") }

    describe "PUT /update_addresses" do
      before do
        stub_const("UpdateUserAddresses", Class.new(Spree::PermissionSets::Base) {
          def activate!
            can :update_addresses, Spree.user_class
          end
        })
        Spree::Config.roles.assign_permissions "user_manager", [UpdateUserAddresses]
      end

      it "updates the address but not the password or email" do
        staff_user
        expect_any_instance_of(Spree.user_class).not_to receive(:password=)

        put solidus_admin.update_addresses_user_path(staff_user), params: {
          user: valid_address_params[:user].merge(email: "changed@example.com", password: "new-password", password_confirmation: "new-password")
        }

        expect(response).to have_http_status(:ok)
        expect(staff_user.reload.bill_address.address1).to eq(address.address1)
        expect(staff_user.email).to eq("staff@example.com")
      end
    end

    describe "GET /edit" do
      it "hides the email, password and role fields for a user with roles" do
        get solidus_admin.edit_user_path(staff_user)

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("user[email]", "user[password]", "user[spree_role_ids]")
      end

      it "shows the email and password fields for a user without roles" do
        get solidus_admin.edit_user_path(user)

        expect(response.body).to include("user[email]", "user[password]")
        expect(response.body).not_to include("user[spree_role_ids]")
      end
    end

    describe "PATCH /update" do
      it "does not change the email, password or roles of a user with roles" do
        admin_role = create(:role, name: "admin")
        staff_user
        expect_any_instance_of(Spree.user_class).not_to receive(:password=)

        patch solidus_admin.user_path(staff_user), params: {
          user: {email: "changed@example.com", password: "new-password", password_confirmation: "new-password", spree_role_ids: [admin_role.id]}
        }

        expect(response).to have_http_status(:see_other)
        expect(staff_user.reload.email).to eq("staff@example.com")
        expect(staff_user.spree_roles).to eq([staff_role])
      end

      it "changes the email and password of a user without roles" do
        user
        expect_any_instance_of(Spree.user_class).to receive(:password=).with("new-password")

        patch solidus_admin.user_path(user), params: {
          user: {email: "changed@example.com", password: "new-password", password_confirmation: "new-password"}
        }

        expect(user.reload.email).to eq("changed@example.com")
      end
    end

    describe "POST /create" do
      it "does not assign roles" do
        admin_role = create(:role, name: "admin")

        post solidus_admin.users_path, params: {
          user: {email: "new@example.com", password: "new-password", password_confirmation: "new-password", spree_role_ids: [admin_role.id]}
        }

        expect(Spree.user_class.find_by!(email: "new@example.com").spree_roles).to be_empty
      end
    end

    context "when the user manager can manage one role" do
      let!(:manageable_role) { create(:role, name: "support") }
      let!(:admin_role) { create(:role, name: "admin") }

      before do
        stub_const("ManageSupportRole", Class.new(Spree::PermissionSets::Base) {
          def activate!
            can :manage, Spree::Role, name: "support"
          end
        })
        Spree::Config.roles.assign_permissions "user_manager", [ManageSupportRole]
      end

      it "offers only that role on the edit form" do
        get solidus_admin.edit_user_path(staff_user)

        expect(response.body).to include("support")
        expect(response.body).not_to include(%(value="#{admin_role.id}"))
      end

      it "adds and removes only that role when updating" do
        patch solidus_admin.user_path(staff_user), params: {user: {spree_role_ids: [manageable_role.id, admin_role.id]}}
        expect(response).to have_http_status(:see_other)
        expect(staff_user.reload.spree_roles).to contain_exactly(staff_role, manageable_role)

        patch solidus_admin.user_path(staff_user), params: {user: {spree_role_ids: [""]}}
        expect(staff_user.reload.spree_roles).to contain_exactly(staff_role)
      end

      it "assigns only that role when creating" do
        post solidus_admin.users_path, params: {
          user: {email: "new@example.com", spree_role_ids: [manageable_role.id, admin_role.id]}
        }

        expect(Spree.user_class.find_by!(email: "new@example.com").spree_roles).to eq([manageable_role])
      end
    end
  end
end
