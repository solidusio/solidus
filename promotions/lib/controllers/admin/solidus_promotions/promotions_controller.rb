# frozen_string_literal: true

module SolidusPromotions
  class PromotionsController < SolidusAdmin::BaseController
    include SolidusAdmin::ControllerHelpers::Search

    search_scope(:active, default: true, &:active)
    search_scope(:draft) { _1.where.not(id: _1.has_benefits.select(:id)) }
    search_scope(:future) { _1.has_benefits.where(starts_at: Time.current..) }
    search_scope(:expired) { _1.has_benefits.where(expires_at: ..Time.current) }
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
        format.html { render component("solidus_promotions/promotions/index").new(page: @page) }
      end
    end

    def destroy
      @promotions = SolidusPromotions::Promotion.where(id: params[:id])
      @promotions.each { authorize! :destroy, _1 }

      SolidusPromotions::Promotion.transaction { @promotions.destroy_all }

      flash[:notice] = t(".success")
      redirect_back_or_to promotions_path, status: :see_other
    end

    private

    def accessible_promotions
      return SolidusPromotions::Promotion.all if current_ability.has_block?(:index, SolidusPromotions::Promotion)

      SolidusPromotions::Promotion.accessible_by(current_ability, :index)
    end

    def load_promotion
      @promotion = SolidusPromotions::Promotion.find_by!(number: params[:id])
      authorize! action_name, @promotion
    end

    def promotion_params
      params.require(:promotion).permit(:user_id, permitted_promotion_attributes)
    end

    def authorization_subject
      SolidusPromotions::Promotion
    end
  end
end
