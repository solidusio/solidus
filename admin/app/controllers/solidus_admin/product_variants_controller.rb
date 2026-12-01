# frozen_string_literal: true

module SolidusAdmin
  class ProductVariantsController < SolidusAdmin::BaseController
    def destroy
      product = Spree::Product.friendly.find(params[:product_id])
      variants = product.variants.where(id: Array.wrap(params[:id]))
      count = variants.size
      variants.destroy_all

      flash[:notice] = t(".success", count:)

      redirect_to product, status: :see_other
    end

    private

    def authorization_subject = Spree::Variant
  end
end
