# frozen_string_literal: true

module SolidusAdmin
  class PromotionsController < SolidusAdmin::BaseController
    include SolidusAdmin::ControllerHelpers::Search

    search_scope(:active, default: true, &:active)
    search_scope(:draft) { _1.where.not(id: _1.has_actions.select(:id)) }
    search_scope(:future) { _1.has_actions.where(starts_at: Time.current..) }
    search_scope(:expired) { _1.has_actions.where(expires_at: ..Time.current) }
    search_scope(:all)

    def index
      promotions = apply_search_to(
        accessible_promotions.order(id: :desc),
        param: :q
      )

      if respond_to?(:paginate, true)
        @page = paginate(promotions)
      else
        set_page_and_extract_portion_from(promotions)
      end

      respond_to do |format|
        format.html { render component("promotions/index").new(page: @page) }
      end
    end

    def destroy
      @promotions = Spree::Promotion.where(id: params[:id])
      @promotions.each { authorize! :destroy, _1 }

      Spree::Promotion.transaction { @promotions.destroy_all }

      flash[:notice] = t(".success")
      redirect_back_or_to promotions_path, status: :see_other
    end

    private

    def accessible_promotions
      return Spree::Promotion.all if current_ability.has_block?(:index, Spree::Promotion)

      Spree::Promotion.accessible_by(current_ability, :index)
    end

    def load_promotion
      @promotion = Spree::Promotion.find_by!(number: params[:id])
      authorize! action_name, @promotion
    end

    def promotion_params
      params.require(:promotion).permit(:user_id, permitted_promotion_attributes)
    end
  end
end
