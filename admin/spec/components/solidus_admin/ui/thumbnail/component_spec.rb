# frozen_string_literal: true

require "spec_helper"

RSpec.describe SolidusAdmin::UI::Thumbnail::Component, type: :component do
  it "renders the overview preview" do
    render_preview(:overview)
  end

  describe ".for" do
    subject { described_class.for(record, **{}) }

    context "variant records" do
      context "when the variant record has no images" do
        let(:record) { create :variant, images: [] }

        it "renders the variant fallback thumbnail" do
          expect(subject.instance_variable_get(:@icon)).to eq "image-add-line"
        end
      end

      context "when the variant record has images" do
        let(:record) { create :variant, images: [create(:image)] }

        before do
          allow_any_instance_of(Spree::ActiveStorageAdapter::Attachment)
            .to receive(:url)
            .with(:small)
            .and_return("/blank.jpg")
        end

        it "renders a thumbnail of the image" do
          expect(subject.instance_variable_get(:@attributes))
            .to include(src: "/blank.jpg")
        end
      end
    end

    context "other records" do
      let(:record) { build :shipping_method }

      it "renders a fallback question mark thumbnail" do
        expect(subject.instance_variable_get(:@icon)).to eq "question-line"
      end
    end
  end
end
