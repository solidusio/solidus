# frozen_string_literal: true

module SolidusAdmin
  class TaxonomiesController < SolidusAdmin::BaseController
    include SolidusAdmin::ControllerHelpers::Search
    include SolidusAdmin::Moveable

    def index
      taxonomies = apply_search_to(
        accessible(Spree::Taxonomy),
        param: :q
      )

      @page = paginate(taxonomies)

      respond_to do |format|
        format.html { render component("taxonomies/index").new(page: @page) }
      end
    end

    def show
      @taxonomy = Spree::Taxonomy.find(params[:id])

      respond_to do |format|
        format.html { render component("taxonomies/show").new(taxonomy: @taxonomy) }
      end
    end

    def destroy
      @taxonomies = Spree::Taxonomy.where(id: params[:id])
      authorize_each! @taxonomies

      Spree::Taxonomy.transaction { @taxonomies.destroy_all }

      flash[:notice] = t(".success")
      redirect_back_or_to taxonomies_path, status: :see_other
    end
  end
end
