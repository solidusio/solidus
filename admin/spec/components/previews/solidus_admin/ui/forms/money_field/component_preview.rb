# frozen_string_literal: true

# @component "ui/forms/money_field"
class SolidusAdmin::UI::Forms::MoneyField::ComponentPreview < ViewComponent::Preview
  include SolidusAdmin::Preview

  def overview
    render_with_template
  end
end
