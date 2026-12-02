# frozen_string_literal: true

class SolidusAdmin::UI::ImageUpload::Component < SolidusAdmin::BaseComponent
  def initialize(url:, turbo_frame:, image: Spree::Image.new, flash: {})
    @url = url
    @turbo_frame = turbo_frame
    @image = image
    @flash = flash
  end

  def error_message = @flash[:error].to_s
end
