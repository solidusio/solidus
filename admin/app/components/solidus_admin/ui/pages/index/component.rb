# frozen_string_literal: true

class SolidusAdmin::UI::Pages::Index::Component < SolidusAdmin::UI::ResourceTable::Component
  include SolidusAdmin::Layout::PageHelpers

  Tab = Struct.new(:text, :href, :current, keyword_init: true)

  def tabs
  end

  def back_url
  end

  def layout = :fixed

  def page_actions
  end

  def sidebar
  end

  def turbo_frames
    []
  end

  def renderable_tabs
    return unless tabs

    tabs.map { |tab| Tab.new(**tab) }
  end

  def title = model_class.model_name.human(count: 2)

  def render_title
    back_url = self.back_url

    safe_join [
      (page_header_back back_url if back_url),
      page_header_title(title)
    ]
  end
end
