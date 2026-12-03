/* TrueReport public report — one module, delegated events, native dialogs. */

const labels = document.body.dataset
const toastEl = document.getElementById("toast")
const filterStatus = document.getElementById("filter-status")
const themeToggle = document.getElementById("themeToggle")
const themeMeta = document.querySelector('meta[name="theme-color"]')
const THEME_KEY = "tr-report-theme"

const partDialog = document.getElementById("part-detail-dialog")
const partVideo = document.getElementById("dialog-part-video")
const lightbox = document.getElementById("photo-lightbox")
const scoringDialog = document.getElementById("scoring-modal")
const pdfDialog = document.getElementById("pdf-language-dialog")
const pdfForm = document.getElementById("pdf-language-form")

let pendingPdfHref = ""

let toastTimer = 0
let partOpener = null
let lightboxOpener = null
let currentPhotos = []
let currentPhotoIndex = 0
let lightboxItems = []
let lightboxIndex = 0
let lightboxSingle = false

/* ---------- small helpers ---------- */

function toast(message) {
  if (!toastEl || !message) return
  toastEl.textContent = message
  toastEl.hidden = false
  window.clearTimeout(toastTimer)
  toastTimer = window.setTimeout(() => { toastEl.hidden = true }, 2600)
}

function announce(button, count) {
  if (!filterStatus) return
  const label = button.querySelector("span")?.textContent?.trim() || ""
  filterStatus.textContent = label ? `${label} · ${count}` : String(count)
}

function lockPage(locked) {
  document.body.classList.toggle("is-locked", locked)
}

function openDialog(dialog) {
  if (!dialog || dialog.open) return
  if (typeof dialog.showModal === "function") dialog.showModal()
  else dialog.setAttribute("open", "")
  lockPage(true)
}

function closeDialog(dialog) {
  if (!dialog) return
  if (typeof dialog.close === "function") dialog.close()
  else dialog.removeAttribute("open")
  if (!document.querySelector("dialog[open]")) lockPage(false)
}

function parseScore(value) {
  const parsed = Number.parseInt(value || "", 10)
  return Number.isFinite(parsed) ? Math.max(0, Math.min(100, parsed)) : 0
}

function passFailOf(trigger) {
  const explicit = trigger.dataset.passFail
  if (explicit) return explicit.toUpperCase()
  const code = trigger.dataset.statusCode || ""
  if (code.includes("DEFECT") || code === "FAIL") return "FAIL"
  if (code.includes("ATTENTION")) return "ATTENTION"
  return "PASS"
}

async function writeClipboard(text) {
  if (!text) return false
  try {
    if (!navigator.clipboard?.writeText) return false
    await navigator.clipboard.writeText(text)
    return true
  } catch {
    return false
  }
}

function flashCopied(button) {
  if (!button) return
  button.classList.add("is-copied")
  window.setTimeout(() => button.classList.remove("is-copied"), 1600)
}

/* ---------- theme ---------- */

function applyTheme(theme, persist) {
  const dark = theme === "dark"
  document.documentElement.dataset.theme = dark ? "dark" : "light"
  themeToggle?.setAttribute("aria-pressed", String(dark))
  themeToggle?.setAttribute("aria-label", dark ? labels.switchToLight : labels.switchToDark)
  themeMeta?.setAttribute("content", dark ? "#0a0f0d" : "#f3f6f5")
  if (persist) {
    try {
      localStorage.setItem(THEME_KEY, dark ? "dark" : "light")
    } catch {
      /* storage disabled: the page still switches for this view */
    }
  }
}

function toggleTheme() {
  applyTheme(document.documentElement.dataset.theme === "dark" ? "light" : "dark", true)
}

applyTheme(document.documentElement.dataset.theme === "dark" ? "dark" : "light", false)

/* ---------- part / video dialog ---------- */

function renderThumbs(title) {
  const strip = document.getElementById("dialog-part-thumbs")
  if (!strip) return
  strip.textContent = ""

  if (currentPhotos.length < 2) {
    strip.hidden = true
    return
  }
  strip.hidden = false

  currentPhotos.forEach((src, index) => {
    const button = document.createElement("button")
    button.type = "button"
    button.className = `dialog-thumb${index === currentPhotoIndex ? " dialog-thumb-active" : ""}`
    button.setAttribute("aria-label", `${title || ""} ${index + 1}`)

    const image = document.createElement("img")
    image.loading = "lazy"
    image.src = src
    image.alt = ""
    button.appendChild(image)

    button.addEventListener("click", () => {
      currentPhotoIndex = index
      const main = document.getElementById("dialog-part-img")
      if (main) main.src = src
      strip.querySelectorAll(".dialog-thumb").forEach((thumb, i) => {
        thumb.classList.toggle("dialog-thumb-active", i === index)
      })
    })
    strip.appendChild(button)
  })
}

function openPartDialog(trigger) {
  if (!partDialog) return
  partOpener = trigger

  const data = trigger.dataset
  const photos = []
  try {
    const parsed = JSON.parse(data.photos || "[]")
    if (Array.isArray(parsed)) parsed.filter(Boolean).forEach((url) => photos.push(url))
  } catch {
    /* a malformed evidence list shows the single fallback photo */
  }
  if (!photos.length && data.img) photos.push(data.img)
  currentPhotos = photos
  currentPhotoIndex = 0

  const passFail = passFailOf(trigger)
  const isFail = passFail === "FAIL"
  const isAttention = passFail === "ATTENTION"
  const score = parseScore(data.score)

  const title = document.getElementById("dialog-part-title")
  const category = document.getElementById("dialog-part-cat")
  const status = document.getElementById("dialog-part-status")
  const badge = document.getElementById("dialog-pass-fail-badge")
  const ribbon = document.getElementById("dialog-status-ribbon")
  const scoreText = document.getElementById("dialog-part-score")
  const measured = document.getElementById("dialog-measured-spec")
  const standard = document.getElementById("dialog-standard-spec")
  const note = document.getElementById("dialog-part-note")
  const scoreBar = document.getElementById("dialog-score-fill")
  const image = document.getElementById("dialog-part-img")
  const photoBox = document.getElementById("dialog-photo-box")
  const video = document.getElementById("dialog-video-box")
  const videoEl = document.getElementById("dialog-part-video")
  const videoCaption = document.getElementById("dialog-video-caption")

  if (title) title.textContent = data.title || ""
  if (category) category.textContent = data.category || ""
  if (status) status.textContent = data.status || ""
  if (scoreText) scoreText.textContent = data.scoreText || (data.score ? `${data.score}/100` : "—")

  if (badge) {
    badge.textContent = isFail ? `✕ ${passFail}` : isAttention ? `⚠ ${passFail}` : `✓ ${passFail}`
    badge.className = `status-bar__badge ${isFail ? "badge-fail" : isAttention ? "badge-attention" : "badge-pass"}`
  }
  if (ribbon) {
    ribbon.className = `status-bar ${isFail ? "ribbon-fail" : isAttention ? "ribbon-attention" : "ribbon-pass"}`
  }

  if (measured) measured.textContent = data.measured || "—"
  if (standard) standard.textContent = data.standard || "—"
  if (note) note.textContent = data.note || ""
  if (scoreBar) {
    scoreBar.value = Math.max(4, score)
    scoreBar.className = score >= 90 ? "fill-green" : score >= 70 ? "fill-amber" : "fill-red"
  }

  if (image) {
    if (photos[0]) image.src = photos[0]
    else image.removeAttribute("src")
    image.alt = data.title || ""
    photoBox?.classList.remove("is-error")
  }
  if (photoBox) photoBox.hidden = photos.length === 0
  renderThumbs(data.title || "")

  if (videoEl) {
    try {
      videoEl.pause()
      if (data.video) {
        videoEl.src = data.video
        videoEl.load()
      } else {
        videoEl.removeAttribute("src")
        videoEl.load()
      }
    } catch {
      /* an unloadable clip leaves the caption visible */
    }
  }
  if (video) {
    video.hidden = !data.video
    video.classList.remove("is-error")
  }
  if (videoCaption) videoCaption.textContent = data.videoCaption || data.caption || ""

  openDialog(partDialog)
}

function closePartDialog() {
  if (!partDialog) return
  if (partVideo) {
    try {
      partVideo.pause()
      partVideo.currentTime = 0
    } catch {
      /* no media loaded */
    }
  }
  closeDialog(partDialog)
  if (partOpener?.isConnected) partOpener.focus({ preventScroll: true })
}

/* ---------- photo lightbox ---------- */

function galleryItems() {
  return Array.from(document.querySelectorAll(".shot")).filter((shot) => !shot.hidden)
}

function showLightboxItem(index) {
  if (!lightboxItems.length) return
  lightboxIndex = (index + lightboxItems.length) % lightboxItems.length
  const item = lightboxItems[lightboxIndex]

  const image = document.getElementById("lightbox-img")
  const caption = document.getElementById("lightbox-caption")
  const note = document.getElementById("lightbox-note")
  const current = document.getElementById("lightbox-counter-current")
  const total = document.getElementById("lightbox-counter-total")

  if (image) {
    image.src = item.dataset.img || item.querySelector("img")?.src || ""
    image.alt = item.dataset.caption || ""
  }
  if (caption) caption.textContent = item.dataset.caption || ""
  if (note) note.textContent = item.dataset.note || ""
  if (current) current.textContent = String(lightboxSingle ? 1 : lightboxIndex + 1)
  if (total) total.textContent = String(lightboxSingle ? 1 : lightboxItems.length)

  lightbox?.querySelectorAll(".lightbox__nav").forEach((nav) => {
    nav.hidden = lightboxSingle || lightboxItems.length < 2
  })
}

function openLightboxFromGallery(trigger) {
  lightboxOpener = trigger
  lightboxItems = galleryItems()
  lightboxSingle = false
  const index = lightboxItems.indexOf(trigger)
  showLightboxItem(index < 0 ? 0 : index)
  openDialog(lightbox)
}

function openLightboxSingle(trigger) {
  lightboxOpener = trigger
  lightboxSingle = true
  lightboxItems = [{
    dataset: {
      img: currentPhotos[currentPhotoIndex] || "",
      caption: trigger.dataset.dialogTitle || document.getElementById("dialog-part-title")?.textContent || "",
      note: document.getElementById("dialog-part-note")?.textContent || "",
    },
    querySelector: () => null,
  }]
  lightboxIndex = 0
  showLightboxItem(0)
  openDialog(lightbox)
}

function closeLightbox() {
  closeDialog(lightbox)
  if (lightboxOpener?.isConnected) lightboxOpener.focus({ preventScroll: true })
}

/* ---------- PDF language chooser ---------- */

function openPdfDialog(trigger) {
  const href = trigger.getAttribute("data-pdf-href") || trigger.getAttribute("href")
  if (!href) return
  pendingPdfHref = href

  const radios = pdfDialog
    ? Array.from(pdfDialog.querySelectorAll('input[name="pdfLanguage"]'))
    : []
  if (!pdfDialog || radios.length === 0) {
    window.location.assign(href)
    return
  }
  if (radios.length === 1) {
    const url = new URL(href, window.location.href)
    url.searchParams.set("lang", radios[0].value)
    window.location.assign(url.toString())
    return
  }
  if (!radios.some((radio) => radio.checked)) radios[0].checked = true
  openDialog(pdfDialog)
}

function submitPdf(event) {
  event.preventDefault()
  if (!pendingPdfHref) return
  const selected = pdfDialog?.querySelector('input[name="pdfLanguage"]:checked')
  const url = new URL(pendingPdfHref, window.location.href)
  if (selected?.value) url.searchParams.set("lang", selected.value)
  closeDialog(pdfDialog)
  window.location.assign(url.toString())
}

/* ---------- zone selector ---------- */

function selectZone(zoneId) {
  if (!zoneId) return
  document.querySelectorAll("[data-zone-select]").forEach((button) => {
    const active = button.dataset.zoneSelect === zoneId
    button.classList.toggle("is-active", active)
    button.setAttribute("aria-pressed", String(active))
  })
  document.querySelectorAll("[data-zone-panel]").forEach((panel) => {
    panel.classList.toggle("is-active", panel.dataset.zonePanel === zoneId)
  })
}

/* ---------- filters ---------- */

function filterChecklist(button) {
  const filter = button.dataset.checklistFilter
  let shown = 0

  document.querySelectorAll(".group").forEach((group) => {
    let groupShown = 0
    group.querySelectorAll(".check-list li").forEach((row) => {
      const check = row.querySelector(".check")
      const match = filter === "ALL" || check?.dataset.result === filter
      row.hidden = !match
      if (match) groupShown += 1
    })
    group.hidden = groupShown === 0
    if (filter !== "ALL" && groupShown > 0) group.open = true
    shown += groupShown
  })

  document.querySelectorAll("[data-checklist-filter]").forEach((chip) => {
    const active = chip === button
    chip.classList.toggle("is-active", active)
    chip.setAttribute("aria-pressed", String(active))
  })
  announce(button, shown)
}

function filterGallery(button) {
  const filter = button.dataset.galleryFilter
  let shown = 0

  document.querySelectorAll(".shot").forEach((shot) => {
    const match = filter === "all" || shot.dataset.category === filter
    shot.hidden = !match
    if (match) shown += 1
  })

  document.querySelectorAll("[data-gallery-filter]").forEach((chip) => {
    const active = chip === button
    chip.classList.toggle("is-active", active)
    chip.setAttribute("aria-pressed", String(active))
  })
  announce(button, shown)
}

/* ---------- contents scrollspy ---------- */

function initContents() {
  const links = Array.from(document.querySelectorAll(".contents a[href^='#']"))
  if (!links.length || !window.IntersectionObserver) return

  const sections = links
    .map((link) => document.querySelector(link.getAttribute("href")))
    .filter(Boolean)
  const visible = new Map()
  const currentLabel = document.getElementById("currentSection")

  const setCurrent = (id) => {
    let current = null
    links.forEach((link) => {
      if (id && link.getAttribute("href") === `#${id}`) {
        link.setAttribute("aria-current", "location")
        current = link
      } else {
        link.removeAttribute("aria-current")
      }
    })
    if (currentLabel) {
      currentLabel.textContent = current?.querySelectorAll("span")[1]?.textContent || ""
    }
  }

  const observer = new IntersectionObserver((entries) => {
    entries.forEach((entry) => {
      if (entry.isIntersecting) visible.set(entry.target.id, entry.boundingClientRect.top)
      else visible.delete(entry.target.id)
    })

    let currentId = ""
    let closest = Infinity
    visible.forEach((top, id) => {
      const distance = Math.abs(top - 120)
      if (distance < closest) {
        closest = distance
        currentId = id
      }
    })

    setCurrent(currentId)
  }, { rootMargin: "-18% 0px -68% 0px", threshold: [0, 0.2] })

  sections.forEach((section) => observer.observe(section))
  setCurrent(sections[0]?.id || "")
}

/* ---------- delegated events ---------- */

function onClick(event) {
  const target = event.target instanceof Element ? event.target : null
  if (!target) return

  const pdfTrigger = target.closest("[data-action='download-pdf']")
  if (pdfTrigger) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
    event.preventDefault()
    openPdfDialog(pdfTrigger)
    return
  }

  if (target.closest("[data-action='close-pdf-language']")) {
    event.preventDefault()
    closeDialog(pdfDialog)
    return
  }

  const copyButton = target.closest("[data-copy-target]")
  if (copyButton) {
    event.preventDefault()
    const selector = copyButton.getAttribute("data-copy-target")
    const source = selector ? document.querySelector(selector) : null
    writeClipboard(source?.textContent?.trim() || "").then((ok) => {
      if (ok) {
        flashCopied(copyButton)
        toast(labels.copied)
      } else {
        toast(labels.copyFailed)
      }
    })
    return
  }

  const openPart = target.closest("[data-action='open-part-dialog'], [data-action='open-video-dialog']")
  if (openPart) {
    event.preventDefault()
    openPartDialog(openPart)
    return
  }

  if (target.closest("[data-action='close-part-dialog']")) {
    event.preventDefault()
    closePartDialog()
    return
  }

  if (target.closest("[data-action='open-photo-dialog']")) {
    event.preventDefault()
    openLightboxSingle(target.closest("[data-action='open-photo-dialog']"))
    return
  }

  if (target.closest("[data-action='open-lightbox']")) {
    event.preventDefault()
    openLightboxFromGallery(target.closest("[data-action='open-lightbox']"))
    return
  }

  if (target.closest("[data-action='close-lightbox']")) {
    event.preventDefault()
    closeLightbox()
    return
  }

  if (target.closest("[data-action='lightbox-prev']")) {
    event.preventDefault()
    showLightboxItem(lightboxIndex - 1)
    return
  }

  if (target.closest("[data-action='lightbox-next']")) {
    event.preventDefault()
    showLightboxItem(lightboxIndex + 1)
    return
  }

  if (target.closest("[data-action='open-scoring-modal']")) {
    event.preventDefault()
    openDialog(scoringDialog)
    return
  }

  if (target.closest("[data-action='close-scoring-modal']")) {
    event.preventDefault()
    closeDialog(scoringDialog)
    return
  }

  const checklistFilter = target.closest("[data-checklist-filter]")
  if (checklistFilter) {
    event.preventDefault()
    filterChecklist(checklistFilter)
    return
  }

  const galleryFilter = target.closest("[data-gallery-filter]")
  if (galleryFilter) {
    event.preventDefault()
    filterGallery(galleryFilter)
    return
  }

  const zoneButton = target.closest("[data-zone-select]")
  if (zoneButton) {
    event.preventDefault()
    selectZone(zoneButton.dataset.zoneSelect)
    return
  }

  const mapPart = target.closest(".map__part[data-zone-id]")
  if (mapPart) {
    event.preventDefault()
    selectZone(mapPart.dataset.zoneId)
    return
  }

  const shareButton = target.closest("#reportShareBtn, #mobileShareBtn")
  if (shareButton) {
    event.preventDefault()
    shareReport(shareButton)
  }
}

function onKeydown(event) {
  if (!lightbox?.open || lightboxSingle) return
  if (event.key !== "ArrowLeft" && event.key !== "ArrowRight") return

  event.preventDefault()
  const rtl = document.documentElement.dir === "rtl"
  const forward = event.key === "ArrowRight" ? !rtl : rtl
  showLightboxItem(lightboxIndex + (forward ? 1 : -1))
}

async function shareReport(button) {
  const url = window.location.href
  const data = { title: document.title, url }

  if (navigator.share) {
    try {
      await navigator.share(data)
      return
    } catch (error) {
      if (error?.name === "AbortError") return
    }
  }

  const ok = await writeClipboard(url)
  if (ok) {
    flashCopied(button)
    toast(labels.shareCopied)
  } else {
    toast(labels.copyFailed)
  }
}

/* ---------- image loading / error states ---------- */

function markImageState(image, failed) {
  const shot = image.closest(".shot")
  if (shot) {
    shot.classList.remove("is-loading")
    if (failed) shot.classList.add("is-error")
    return
  }
  const proof = image.closest(".proof")
  if (proof && failed) proof.classList.add("is-error")
  const plate = image.closest(".cover__plate")
  if (plate && failed) plate.classList.add("is-error")
}

/* ---------- boot ---------- */

const controller = new AbortController()
const { signal } = controller
window.addEventListener("pagehide", () => controller.abort(), { once: true })

document.addEventListener("click", onClick, { signal })
document.addEventListener("keydown", onKeydown, { signal })
themeToggle?.addEventListener("click", toggleTheme, { signal })
pdfForm?.addEventListener("submit", submitPdf, { signal })

document.addEventListener("load", (event) => {
  if (event.target instanceof HTMLImageElement) markImageState(event.target, false)
}, { capture: true, signal })

document.addEventListener("error", (event) => {
  if (event.target instanceof HTMLImageElement) markImageState(event.target, true)
  if (event.target instanceof HTMLVideoElement) {
    event.target.closest(".proof")?.classList.add("is-error")
  }
}, { capture: true, signal })

partDialog?.addEventListener("click", (event) => {
  if (event.target === partDialog) closePartDialog()
})
partDialog?.addEventListener("close", () => {
  if (partVideo) {
    try {
      partVideo.pause()
      partVideo.currentTime = 0
    } catch {
      /* no media loaded */
    }
  }
  lockPage(Boolean(document.querySelector("dialog[open]")))
})
scoringDialog?.addEventListener("click", (event) => {
  if (event.target === scoringDialog) closeDialog(scoringDialog)
})
scoringDialog?.addEventListener("close", () => {
  lockPage(Boolean(document.querySelector("dialog[open]")))
})
lightbox?.addEventListener("close", () => {
  lockPage(Boolean(document.querySelector("dialog[open]")))
})
pdfDialog?.addEventListener("click", (event) => {
  if (event.target === pdfDialog) closeDialog(pdfDialog)
})
pdfDialog?.addEventListener("close", () => {
  pendingPdfHref = ""
  lockPage(Boolean(document.querySelector("dialog[open]")))
})

document.getElementById("reportLanguageSelect")?.addEventListener("change", (event) => {
  const select = event.target
  if (!(select instanceof HTMLSelectElement)) return
  const url = new URL(window.location.href)
  url.searchParams.set("lang", select.value)
  window.location.assign(url.toString())
})

document.querySelectorAll(".shot img").forEach((image) => {
  if (!image.complete) image.closest(".shot")?.classList.add("is-loading")
})

const initialZone = document.querySelector("[data-zone-select].is-active")?.dataset.zoneSelect
if (initialZone) selectZone(initialZone)

initContents()
