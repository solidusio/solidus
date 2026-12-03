# frozen_string_literal: true

class SolidusAdmin::AdjustmentsController < SolidusAdmin::BaseController
  before_action :load_order

  def index
    load_adjustments

    respond_to do |format|
      format.html do
        render component("orders/show/adjustments/index").new(
          order: @order,
          adjustments: @adjustments
        )
      end
    end
  end

  def lock
    @adjustments = @order.all_adjustments.not_finalized.where(id: params[:id])
    authorize_each! @adjustments
    @adjustments.each(&:finalize!)
    flash[:notice] = t(".success")

    redirect_to order_adjustments_path(@order), status: :see_other
  end

  def unlock
    @adjustments = @order.all_adjustments.finalized.where(id: params[:id])
    authorize_each! @adjustments
    @adjustments.each(&:unfinalize!)
    flash[:notice] = t(".success")

    redirect_to order_adjustments_path(@order), status: :see_other
  end

  def destroy
    @adjustments = @order.all_adjustments.where(id: params[:id])
    authorize_each! @adjustments
    @adjustments.destroy_all
    flash[:notice] = t(".success")

    redirect_to order_adjustments_path(@order), status: :see_other
  end

  private

  def load_adjustments
    @adjustments = accessible(@order.all_adjustments)
      .order("adjustable_type ASC, created_at ASC")
      .ransack(params[:q])
      .result
  end

  def load_order
    @order = Spree::Order.find_by!(number: params[:order_id])
    authorize! :show, @order
  end
end
