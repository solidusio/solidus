# frozen_string_literal: true

require "spec_helper"

module Spree::Api
  describe "Users", type: :request do
    let(:user) { create(:user, spree_api_key: SecureRandom.hex) }
    let(:stranger) { create(:user, email: "stranger@example.com") }
    let(:attributes) { [:id, :email, :created_at, :updated_at, :customer_metadata] }

    context "as a normal user" do
      it "can get own details" do
        get spree.api_user_path(user.id), params: {token: user.spree_api_key}

        expect(json_response["email"]).to eq user.email
      end

      it "can view customer_metadata" do
        get spree.api_user_path(user.id), params: {token: user.spree_api_key}

        expect(json_response["email"]).to eq user.email
        expect(json_response).to have_key("customer_metadata")
      end

      it "cannot view admin_metadata" do
        get spree.api_user_path(user.id), params: {token: user.spree_api_key}

        expect(json_response["email"]).to eq user.email
        expect(json_response).not_to have_key("admin_metadata")
      end

      it "cannot get other users details" do
        get spree.api_user_path(stranger.id), params: {token: user.spree_api_key}

        assert_not_found!
      end

      it "can learn how to create a new user" do
        get spree.new_api_user_path, params: {token: user.spree_api_key}
        expect(json_response["attributes"]).to eq(attributes.map(&:to_s))
      end

      it "can create a new user" do
        user_params = {
          email: "new@example.com", password: "spree123", password_confirmation: "spree123"
        }

        post spree.api_users_path, params: {user: user_params, token: user.spree_api_key}
        expect(json_response["email"]).to eq "new@example.com"
      end

      it "can create a new user with customer_metadata" do
        user_params = {
          email: "new@example.com", password: "spree123", password_confirmation: "spree123", customer_metadata: {"username" => "newuser"}
        }

        post spree.api_users_path, params: {user: user_params, token: user.spree_api_key}

        expect(json_response["email"]).to eq "new@example.com"
        expect(json_response["customer_metadata"]).to eq({"username" => "newuser"})
        expect(json_response).not_to have_key("admin_metadata")
      end

      it "cannot create a new user with invalid attributes" do
        allow_any_instance_of(Spree::LegacyUser).to receive(:save).and_return(false)

        post spree.api_users_path, params: {user: {email: "foo@example.com"}, token: user.spree_api_key}
        expect(response.status).to eq(422)
        expect(json_response["error"]).to eq("Invalid resource. Please fix errors and try again.")
      end

      it "can update own details" do
        country = create(:country)
        state = create(:state)

        put spree.api_user_path(user.id), params: {token: user.spree_api_key, user: {
          email: "mine@example.com",
          bill_address_attributes: {
            name: "First Last",
            address1: "1 Test Rd",
            city: "City",
            country_id: country.id,
            state_id: state.id,
            zipcode: "55555",
            phone: "5555555555"
          },
          ship_address_attributes: {
            name: "First Last",
            address1: "1 Test Rd",
            city: "City",
            country_id: country.id,
            state_id: state.id,
            zipcode: "55555",
            phone: "5555555555"
          }
        }}
        expect(json_response["email"]).to eq "mine@example.com"
        expect(json_response["bill_address"]).to_not be_nil
        expect(json_response["ship_address"]).to_not be_nil
      end

      it "can update own details in JSON with unwrapped parameters (Rails default)" do
        country = create(:country)
        state = create(:state)

        put spree.api_user_path(user.id),
          headers: {CONTENT_TYPE: "application/json"},
          params: {
            token: user.spree_api_key,
            email: "mine@example.com",
            bill_address_attributes: {
              name: "First Last",
              address1: "1 Test Rd",
              city: "City",
              country_id: country.id,
              state_id: state.id,
              zipcode: "55555",
              phone: "5555555555"
            },
            ship_address_attributes: {
              name: "First Last",
              address1: "1 Test Rd",
              city: "City",
              country_id: country.id,
              state_id: state.id,
              zipcode: "55555",
              phone: "5555555555"
            }
          }.to_json
        expect(json_response["email"]).to eq "mine@example.com"
        expect(json_response["bill_address"]).to_not be_nil
        expect(json_response["ship_address"]).to_not be_nil
      end

      it "cannot update other users details" do
        put spree.api_user_path(stranger.id), params: {token: user.spree_api_key, user: {email: "mine@example.com"}}
        assert_not_found!
      end

      it "cannot delete itself" do
        delete spree.api_user_path(user.id), params: {token: user.spree_api_key}
        expect(response.status).to eq(403)
      end

      it "cannot delete other user" do
        delete spree.api_user_path(stranger.id), params: {token: user.spree_api_key}
        assert_not_found!
      end

      it "should only get own details on index" do
        2.times { create(:user) }
        get spree.api_users_path, params: {token: user.spree_api_key}

        expect(Spree.user_class.count).to eq 3
        expect(json_response["count"]).to eq 1
        expect(json_response["users"].size).to eq 1
      end
    end

    context "as an admin" do
      before { stub_authentication! }

      sign_in_as_admin!

      it "gets all users" do
        allow(Spree::LegacyUser).to receive(:find_by).with(hash_including(:spree_api_key)) { current_api_user }

        2.times { create(:user) }

        get spree.api_users_path
        expect(Spree.user_class.count).to eq 2
        expect(json_response["count"]).to eq 2
        expect(json_response["users"].size).to eq 2
      end

      it "loads user addresses without an N+1" do
        allow(Spree::LegacyUser).to receive(:find_by).with(hash_including(:spree_api_key)) { current_api_user }

        3.times { create(:user_with_addresses) }

        expect { get spree.api_users_path }.to make_database_queries(matching: /from .spree_addresses./i, count: 1)
      end

      it "can control the page size through a parameter" do
        2.times { create(:user) }
        get spree.api_users_path, params: {per_page: 1}
        expect(json_response["count"]).to eq(1)
        expect(json_response["current_page"]).to eq(1)
        expect(json_response["pages"]).to eq(2)
      end

      it "can query the results through a paramter" do
        expected_result = create(:user, email: "brian@solidus.io")
        get spree.api_users_path, params: {q: {email_cont: "brian"}}
        expect(json_response["count"]).to eq(1)
        expect(json_response["users"].first["email"]).to eq expected_result.email
      end

      it "can view admin_metadata" do
        allow(Spree::LegacyUser).to receive(:find_by).with(hash_including(:spree_api_key)) { current_api_user }

        2.times { create(:user) }

        get spree.api_users_path
        expect(Spree.user_class.count).to eq 2
        expect(json_response["count"]).to eq 2
        expect(json_response["users"].size).to eq 2
        expect(json_response["users"].first).to have_key("admin_metadata")
      end

      it "can create" do
        post spree.api_users_path, params: {user: {email: "new@example.com", password: "spree123", password_confirmation: "spree123"}}
        expect(json_response).to have_attributes(attributes)
        expect(response.status).to eq(201)
      end

      it "can update" do
        post spree.api_users_path, params: {user: {email: "existing@example.com"}}
        expect(json_response).to have_attributes(attributes)
        expect(response.status).to eq(201)
      end

      it "can update admin_metadata" do
        post spree.api_users_path, params: {user: {email: "existing@example.com", admin_metadata: {"user_type" => "regular"}}}

        expect(json_response).to have_attributes(attributes)
        expect(response.status).to eq(201)
        expect(json_response["admin_metadata"]).to eq({"user_type" => "regular"})
      end

      it "can destroy user without orders" do
        user.orders.destroy_all
        delete spree.api_user_path(user)
        expect(response.status).to eq(204)
      end

      unless Spree.user_class.method_defined?(:discard)
        it "softs-deletes when user is soft-deletable" do
          soft_deleted = false
          Spree.user_class.define_method(:discard) { soft_deleted = true }
          delete spree.api_user_path(user)
          expect(response.status).to eq(204)
          expect(soft_deleted).to be(true)
        ensure
          Spree.user_class.undef_method(:discard)
        end
      end

      it "cannot destroy user with orders" do
        create(:completed_order_with_totals, user:)
        delete spree.api_user_path(user)
        expect(response.status).to eq(422)
        expect(json_response).to eq({"error" => "Cannot delete record."})
      end

      it "returns distinct search results" do
        distinct_user = create(:user, email: "distinct_test@solidus.com")
        distinct_user.addresses << create(:address)
        distinct_user.addresses << create(:address)
        get spree.api_users_path, params: {
          q: {
            m: "or",
            email_start: "distinct_test",
            name_start: "distinct_test"
          }
        }
        expect(json_response["count"]).to eq(1)
        expect(json_response["users"].first["email"]).to eq distinct_user.email
      end
    end

    context "updating passwords" do
      let(:password_params) { {password: "diff123", password_confirmation: "diff123"} }
      let(:updated_attributes) { [] }

      before do
        allow_any_instance_of(Spree.user_class).to receive(:update).and_wrap_original do |original, attributes|
          updated_attributes.concat(attributes.keys)
          original.call(attributes)
        end
      end

      it "allows a user to update their own password" do
        put spree.api_user_path(user.id), params: {token: user.spree_api_key, user: password_params}

        expect(response.status).to eq(200)
        expect(updated_attributes).to match_array(%w[password password_confirmation])
      end

      context "with the user management permission set" do
        before do
          Spree::Config.roles.assign_permissions "user_manager", [Spree::PermissionSets::UserManagement]
          user.spree_roles << create(:role, name: "user_manager")
        end

        it "allows updating the password of a user without roles" do
          put spree.api_user_path(stranger.id), params: {token: user.spree_api_key, user: password_params}

          expect(response.status).to eq(200)
          expect(updated_attributes).to match_array(%w[password password_confirmation])
        end

        it "ignores the password of a user with roles" do
          admin = create(:admin_user)

          put spree.api_user_path(admin.id), params: {token: user.spree_api_key, user: password_params}

          expect(response.status).to eq(200)
          expect(updated_attributes).to be_empty
        end
      end
    end

    context "with the user management permission set" do
      before do
        Spree::Config.roles.assign_permissions "user_manager", [Spree::PermissionSets::UserManagement]
        user.spree_roles << create(:role, name: "user_manager")
      end

      it "can create a user with admin_metadata" do
        post spree.api_users_path, params: {token: user.spree_api_key, user: {email: "new@example.com", admin_metadata: {"user_type" => "regular"}}}

        expect(response.status).to eq(201)
        expect(Spree.user_class.find_by(email: "new@example.com").admin_metadata).to eq({"user_type" => "regular"})
      end

      it "can update admin_metadata on another user" do
        put spree.api_user_path(stranger.id), params: {token: user.spree_api_key, user: {admin_metadata: {"user_type" => "vip"}}}

        expect(response.status).to eq(200)
        expect(stranger.reload.admin_metadata).to eq({"user_type" => "vip"})
      end
    end
  end
end
