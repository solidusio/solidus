# frozen_string_literal: true

module SolidusAdmin
  class ShippingMethodsController < SolidusAdmin::ResourcesController
    before_action :validate_calculator_type, only: [:create, :update]

    def destroy
      @resource = resource_class.where(id: params[:id])
      authorize_each! @resource

      resource_class.transaction { @resource.discard_all }

      flash[:notice] = t(".success")

      respond_to do |format|
        format.html { redirect_back_or_to after_destroy_path, status: :see_other }
        format.turbo_stream if prefer_turbo_stream?
      end
    end

    private

    def resource_class = Spree::ShippingMethod

    def permitted_resource_params
      params.require(:shipping_method).permit(
        :name,
        :admin_name,
        :code,
        :carrier,
        :service_level,
        :tracking_url,
        :available_to_all,
        :available_to_users,
        :calculator_type,
        :tax_category_id,
        store_ids: [],
        stock_location_ids: [],
        zone_ids: [],
        shipping_category_ids: [],
        calculator_attributes:
      )
    end

    def calculator_attributes
      calculators.flat_map do |calculator_class|
        # Use `calculator_class.permitted_preference_attributes` once solidus_core >= 4.8.1 is required.
        calculator_class.new.admin_form_preference_names.map { :"preferred_#{_1}" }
      end
    end

    def calculators
      Rails.application.config.spree.calculators.shipping_methods
    end

    def validate_calculator_type
      calculator_type = params.dig(:shipping_method, :calculator_type)
      return if calculator_type.nil? || calculators.map(&:name).include?(calculator_type)

      @resource ||= resource_class.new(permitted_resource_params.except(:calculator_type, :calculator_attributes))
      @resource.errors.add(:calculator_type, :invalid)

      page_component = @resource.persisted? ? edit_component.new(@resource) : new_component.new(@resource)
      render_resource_form_with_errors(page_component)
    end
  end
end
