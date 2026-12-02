# frozen_string_literal: true

require "spec_helper"

RSpec.describe SolidusAdmin::UI::ImageUpload::Component, type: :component do
  let(:component) { described_class.new(url: "/images", turbo_frame: :new_image) }

  it "renders the overview preview" do
    render_preview(:overview)
  end

  it "renders a file upload form inside a modal" do
    render_inline(component)

    expect(page).to have_css("turbo-frame#new_image dialog form[action='/images']")
    expect(page).to have_field("image_attachment", type: :file, visible: :all)
    expect(page).to have_content("or drag and drop them here")
  end

  it "renders an error message from the flash" do
    render_inline(described_class.new(url: "/images", turbo_frame: :new_image, flash: {error: "Attachment is not an image"}))

    expect(page).to have_content("Upload failed")
    expect(page).to have_content("Attachment is not an image")
  end
end
