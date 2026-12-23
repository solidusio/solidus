# frozen_string_literal: true

module SolidusAdmin
  class ResourcesController < SolidusAdmin::BaseController
    DEFAULT_PER_PAGE = 20

    include SolidusAdmin::ControllerHelpers::Search

    helper_method :search_filter_params, :resource_form_frame

    before_action :set_paginated_resources, only: %i[index]
    before_action :set_resource, only: %i[edit update]

    # GET /index
    #
    # Uses {set_paginated_resources} to set @resources
    # and an instance variable with the plural name of the resource.
    #
    # Uses {paginate} to set @page for pagination.
    #
    # @see set_paginated_resources
    # @see resources_collection
    def index
      respond_to do |format|
        format.html { render index_component.new(page: @page) }
        format.json do
          set_pagination_headers(@page)
          render json: blueprint.render(@page.records, view: blueprint_view)
        end
      end
    end

    def new
      @resource ||= resource_class.new
      authorize! :new, @resource
      render new_component.new(@resource)
    end

    def create
      @resource ||= resource_class.new(permitted_resource_params)
      authorize! :create, @resource

      if @resource.save
        flash[:notice] = t(".success")

        respond_to do |format|
          format.html { redirect_to after_create_path, status: :see_other }
          format.turbo_stream if prefer_turbo_stream?
        end
      else
        page_component = new_component.new(@resource)
        render_resource_form_with_errors(page_component)
      end
    end

    def edit
      respond_to do |format|
        format.html { render edit_component.new(@resource) }
      end
    end

    def update
      if @resource.update(permitted_resource_params)
        flash[:notice] = t(".success")

        respond_to do |format|
          format.html { redirect_to after_update_path, status: :see_other }
          format.turbo_stream if prefer_turbo_stream?
        end
      else
        page_component = edit_component.new(@resource)
        render_resource_form_with_errors(page_component)
      end
    end

    def destroy
      @resource = resource_class.where(id: params[:id])
      authorize_each! @resource

      resource_class.transaction { @resource.destroy_all }

      flash[:notice] = t(".success")

      respond_to do |format|
        format.html { redirect_back_or_to after_destroy_path, status: :see_other }
        format.turbo_stream if prefer_turbo_stream?
      end
    end

    private

    def search_filter_params
      request.params.slice(:q, :page)
    end

    def set_paginated_resources
      @resources ||= apply_search_to(
        accessible(resources_collection),
        param: :q
      ).tap do |resources|
        instance_variable_set("@#{plural_resource_name}", resources)
        @page = paginate(resources, ordered_by: resources_sorting_options, per_page:)
      end
    end

    def resources_sorting_options
      {id: :desc}
    end

    def per_page
      DEFAULT_PER_PAGE
    end

    def resources_collection
      resource_class.all
    end

    def set_resource
      @resource ||= resource_class.find(params[:id]).tap do |resource|
        authorize! action_name.to_sym, resource
        instance_variable_set("@#{resource_name}", resource)
      end
    end

    def resource_class
      raise NotImplementedError,
        "You must implement the resource_class method in #{self.class}"
    end

    def resource_name
      resource_class.model_name.singular_route_key
    end

    def plural_resource_name
      resource_class.model_name.route_key
    end

    def index_component
      component("#{plural_resource_name}/index")
    end

    def new_component
      component("#{plural_resource_name}/new")
    end

    def edit_component
      component("#{plural_resource_name}/edit")
    end

    def render_resource_form_with_errors(page_component)
      set_base_errors_flash

      respond_to do |format|
        format.html do
          render page_component, status: :unprocessable_entity
        end
        format.turbo_stream do
          streams = [turbo_stream.replace(resource_form_frame, page_component)]
          streams << turbo_stream.replace("flash_alerts", component("layout/flashes/alerts").new(alerts: flash[:alert])) if flash[:alert]

          render turbo_stream: streams, status: :unprocessable_entity
        end
      end
    end

    # Errors on the resource itself (i.e. not on one of its attributes) have no
    # form field to be shown next to, so they are shown in an alert instead.
    #
    # Override this method to show them differently for a given resource.
    def set_base_errors_flash
      # Some controllers keep the record in another instance variable.
      return unless @resource

      base_errors = @resource.errors[:base]
      return if base_errors.empty?

      flash.now[:alert] = {danger: {message: base_errors.join("\n")}}
    end

    def permitted_resource_params
      raise NotImplementedError,
        "You must implement the permitted_resource_params method in #{self.class}"
    end

    def after_create_path
      solidus_admin.send("#{plural_resource_name}_path", **search_filter_params)
    end

    def after_update_path
      solidus_admin.send("#{plural_resource_name}_path", **search_filter_params)
    end

    def after_destroy_path
      solidus_admin.send("#{plural_resource_name}_path", **search_filter_params)
    end

    def blueprint
      raise NotImplementedError,
        "You must implement the blueprint method in #{self.class}"
    end

    def blueprint_view
      raise NotImplementedError,
        "You must implement the blueprint_view method in #{self.class}"
    end

    def resource_form_frame
      :resource_form
    end

    def prefer_turbo_stream? = false
  end
end
