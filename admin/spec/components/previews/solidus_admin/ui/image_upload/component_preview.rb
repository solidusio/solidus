# frozen_string_literal: true

# @component "ui/image_upload"
class SolidusAdmin::UI::ImageUpload::ComponentPreview < ViewComponent::Preview
  include SolidusAdmin::Preview

  def overview
    render_with_template
  end
end
