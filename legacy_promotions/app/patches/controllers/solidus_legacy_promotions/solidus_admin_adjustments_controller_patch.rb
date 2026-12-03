# frozen_string_literal: true

module SolidusLegacyPromotions
  module SolidusAdminAdjustmentsControllerPatch
    private

    def load_adjustments
      @adjustments = accessible_adjustments
        .eligible
        .order("adjustable_type ASC, created_at ASC")
        .ransack(params[:q])
        .result
    end

    def accessible_adjustments
      adjustments = @order.all_adjustments
      return adjustments if current_ability.has_block?(:index, Spree::Adjustment)

      adjustments.accessible_by(current_ability, :index)
    end

    if Object.const_defined?("SolidusAdmin::AdjustmentsController")
      SolidusAdmin::AdjustmentsController.prepend self
    end
  end
end
