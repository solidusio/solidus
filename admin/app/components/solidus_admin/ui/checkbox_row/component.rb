# frozen_string_literal: true

class SolidusAdmin::UI::CheckboxRow::Component < SolidusAdmin::BaseComponent
  def initialize(form, method, options:, row_title:, layout: :default, **attributes)
    @options = options
    @row_title = row_title
    @form = form
    @method = method
    @layout = layout
    @attributes = attributes
  end

  def option_checkbox(option)
    checked = @form.object.try(@method.to_sym)&.include?(option[:id])
    @form.check_box(@method.to_s, {checked:, multiple: true, **@attributes}, option[:id], nil)
  end
end
