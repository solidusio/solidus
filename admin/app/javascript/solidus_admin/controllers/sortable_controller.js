import { Controller } from "@hotwired/stimulus"
import Sortable from "sortablejs"
import { patch } from '@rails/request.js'
import { Turbo } from "@hotwired/turbo-rails"

export default class extends Controller {
  static values = {
    param: { type: String, default: 'position' },
    handle: { type: String, default: null },
    animation: { type: Number, default: 150 },
    page: { type: Number },
    perPage: { type: Number },
    turboFrame: { type: String, default: null },
    group: String,
    responseKind: { type: String, default: 'js' },
  }

  connect() {
    this.sortable ??= Sortable.create(this.element, {
      onEnd: this.onEnd.bind(this),
      animation: this.animationValue,
      handle: this.handleValue,
      group: this.groupValue || undefined,
    })
  }

  async onEnd({ item, newIndex, to }) {
    if (!item.dataset.sortableUrl) return

    const data = new FormData()
    if (to.dataset.sortableParentId) data.append("parent_id", to.dataset.sortableParentId)
    let newPosition = newIndex + 1;
    if (this.pageValue && this.perPageValue) {
      const offset = (this.pageValue - 1) * this.perPageValue;
      newPosition += offset;
    }
    data.append(this.paramValue, newPosition)

    await patch(item.dataset.sortableUrl, { body: data, responseKind: this.responseKindValue })

    if (this.turboFrameValue) {
      Turbo.visit(window.location.href, { action: "replace" })
    }
  }

  disconnect() {
    if (this.element.isConnected) return

    this.sortable.destroy()
    this.sortable = null
  }
}
