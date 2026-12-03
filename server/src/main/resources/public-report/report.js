/* TrueReport Public Report Interactive Features */

var currentPartImg = '';
var currentPartCaption = '';
var currentPartNote = '';
var currentPartPhotos = [];
var currentPartPhotoIndex = 0;

function openPartDialog(el) {
  var dialog = document.getElementById('part-detail-dialog');
  if (!dialog) return;

  var title = el.getAttribute('data-title') || '';
  var cat = el.getAttribute('data-category') || '';
  var status = el.getAttribute('data-status') || el.getAttribute('data-status-label') || '';
  var statusCode = el.getAttribute('data-status-code') || '';
  var passFail = el.getAttribute('data-pass-fail') || '';
  var score = parseInt(el.getAttribute('data-score') || '100', 10);
  var scoreText = el.getAttribute('data-score-text') || (score + '/100');
  var measured = el.getAttribute('data-measured') || '';
  var standard = el.getAttribute('data-standard') || '';
  var note = el.getAttribute('data-note') || '';
  var img = el.getAttribute('data-img') || '';
  var photosRaw = el.getAttribute('data-photos') || '';
  var photos = [];
  if (photosRaw) {
    try {
      var parsed = JSON.parse(photosRaw);
      if (Array.isArray(parsed)) photos = parsed.filter(Boolean);
    } catch (e) {
      photos = [];
    }
  }
  if (!photos.length && img) photos = [img];
  var video = el.getAttribute('data-video') || '';
  var videoCaption = el.getAttribute('data-video-caption') || el.getAttribute('data-caption') || '';

  if (!passFail) {
    if (statusCode === 'DEFECT_FOUND' || statusCode === 'DEFECT' || statusCode === 'FAIL') {
      passFail = 'FAIL';
    } else if (statusCode === 'ATTENTION_RECOMMENDED' || statusCode === 'ATTENTION') {
      passFail = 'ATTENTION';
    } else {
      passFail = 'PASS';
    }
  }

  currentPartPhotos = photos;
  currentPartPhotoIndex = 0;
  currentPartImg = photos.length ? photos[0] : '';
  currentPartCaption = title + (status ? ' - ' + status : '');
  currentPartNote = note;

  var titleEl = document.getElementById('dialog-part-title');
  var catEl = document.getElementById('dialog-part-cat');
  var statusEl = document.getElementById('dialog-part-status');
  var passFailBadgeEl = document.getElementById('dialog-pass-fail-badge');
  var statusRibbonEl = document.getElementById('dialog-status-ribbon');
  var scoreEl = document.getElementById('dialog-part-score');
  var measuredEl = document.getElementById('dialog-measured-spec');
  var standardEl = document.getElementById('dialog-standard-spec');
  var scoreFillEl = document.getElementById('dialog-score-fill');
  var noteEl = document.getElementById('dialog-part-note');
  var imgEl = document.getElementById('dialog-part-img');
  var videoEl = document.getElementById('dialog-part-video');
  var videoCapEl = document.getElementById('dialog-video-caption');

  if (titleEl) titleEl.textContent = title;
  if (catEl) catEl.textContent = cat;

  var isFail = (statusCode === 'DEFECT_FOUND' || statusCode === 'DEFECT' || passFail.indexOf('FAIL') !== -1);
  var isAttn = (statusCode === 'ATTENTION_RECOMMENDED' || statusCode === 'ATTENTION' || passFail.indexOf('ATTENTION') !== -1);

  if (passFailBadgeEl) {
    if (isFail) {
      passFailBadgeEl.textContent = '✕ ' + passFail;
      passFailBadgeEl.className = 'badge-status-pill badge-fail';
    } else if (isAttn) {
      passFailBadgeEl.textContent = '⚠ ' + passFail;
      passFailBadgeEl.className = 'badge-status-pill badge-attention';
    } else {
      passFailBadgeEl.textContent = '✓ ' + passFail;
      passFailBadgeEl.className = 'badge-status-pill badge-pass';
    }
  }

  if (statusRibbonEl) {
    statusRibbonEl.className = 'dialog-status-ribbon ' + (isFail ? 'ribbon-fail' : (isAttn ? 'ribbon-attention' : 'ribbon-pass'));
  }

  if (statusEl) {
    statusEl.textContent = status;
  }

  if (scoreEl) {
    scoreEl.textContent = scoreText;
    scoreEl.className = 'dialog-score-pill ' + (score >= 90 ? 'score-high' : (score >= 70 ? 'score-mid' : 'score-low'));
  }

  if (measuredEl) measuredEl.textContent = measured;
  if (standardEl) standardEl.textContent = standard;

  if (scoreFillEl) {
    scoreFillEl.style.width = Math.max(10, Math.min(100, score)) + '%';
    scoreFillEl.className = 'dialog-score-fill ' + (score >= 90 ? 'fill-green' : (score >= 70 ? 'fill-amber' : 'fill-red'));
  }

  if (noteEl) noteEl.textContent = note;

  if (imgEl) {
    imgEl.src = currentPartImg || '';
    imgEl.alt = title;
  }
  renderPartThumbs(title);

  var photoBox = document.getElementById('dialog-photo-box');
  if (photoBox) {
    photoBox.style.display = currentPartImg ? '' : 'none';
  }

  var videoBox = document.getElementById('dialog-video-box');
  if (videoEl) {
    try {
      videoEl.pause();
      if (video) {
        videoEl.src = video;
        videoEl.load();
      } else {
        videoEl.removeAttribute('src');
        videoEl.load();
      }
    } catch (e) {
      console.warn('Video load error', e);
    }
  }
  if (videoBox) {
    videoBox.style.display = video ? '' : 'none';
  }

  if (videoCapEl) videoCapEl.textContent = videoCaption;

  try {
    if (typeof dialog.showModal === 'function') {
      dialog.showModal();
    } else {
      dialog.setAttribute('open', 'true');
    }
  } catch (err) {
    dialog.setAttribute('open', 'true');
  }
  document.body.classList.add('modal-open');
}

function closePartDialog() {
  var dialog = document.getElementById('part-detail-dialog');
  if (!dialog) return;

  var video = document.getElementById('dialog-part-video');
  if (video) {
    try {
      video.pause();
      video.currentTime = 0;
    } catch (e) {}
  }

  try {
    if (typeof dialog.close === 'function') {
      dialog.close();
    } else {
      dialog.removeAttribute('open');
    }
  } catch (err) {
    dialog.removeAttribute('open');
  }
  document.body.classList.remove('modal-open');
}

function openPhotoFromDialog() {
  if (!currentPartImg) return;
  openLightboxDirect(currentPartImg, currentPartCaption, currentPartNote);
}

function renderPartThumbs(title) {
  var strip = document.getElementById('dialog-part-thumbs');
  if (!strip) return;
  strip.textContent = '';
  if (currentPartPhotos.length < 2) {
    strip.style.display = 'none';
    return;
  }
  strip.style.display = '';
  currentPartPhotos.forEach(function (src, i) {
    var btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'dialog-thumb' + (i === currentPartPhotoIndex ? ' dialog-thumb-active' : '');
    btn.setAttribute('role', 'listitem');
    btn.setAttribute('aria-label', (title || '') + ' - photo ' + (i + 1));
    var thumb = document.createElement('img');
    thumb.loading = 'lazy';
    thumb.src = src;
    thumb.alt = '';
    btn.appendChild(thumb);
    btn.addEventListener('click', function (e) {
      e.preventDefault();
      e.stopPropagation();
      currentPartPhotoIndex = i;
      currentPartImg = src;
      var main = document.getElementById('dialog-part-img');
      if (main) main.src = src;
      Array.prototype.forEach.call(strip.children, function (child, j) {
        child.className = 'dialog-thumb' + (j === i ? ' dialog-thumb-active' : '');
      });
    });
    strip.appendChild(btn);
  });
}

var currentGalleryIndex = 0;
var activeGalleryCards = [];

function updateActiveGalleryCards() {
  var allCards = Array.from(document.querySelectorAll('.gallery-masonry-card'));
  activeGalleryCards = allCards.filter(function (card) {
    return card.style.display !== 'none';
  });
}

function showGalleryImageAtIndex(index) {
  if (!activeGalleryCards.length) updateActiveGalleryCards();
  if (!activeGalleryCards.length) return;

  if (index < 0) {
    index = activeGalleryCards.length - 1;
  } else if (index >= activeGalleryCards.length) {
    index = 0;
  }
  currentGalleryIndex = index;

  var card = activeGalleryCards[currentGalleryIndex];
  var imgSrc = card.getAttribute('data-img') || (card.querySelector('img') ? card.querySelector('img').src : '');
  var caption = card.getAttribute('data-caption') || '';
  var note = card.getAttribute('data-note') || '';

  var img = document.getElementById('lightbox-img');
  var captionEl = document.getElementById('lightbox-caption');
  var noteEl = document.getElementById('lightbox-note');
  var currentNumEl = document.getElementById('lightbox-counter-current');
  var totalNumEl = document.getElementById('lightbox-counter-total');

  if (img) img.src = imgSrc || '';
  if (captionEl) captionEl.textContent = caption || '';
  if (noteEl) noteEl.textContent = note || '';
  if (currentNumEl) currentNumEl.textContent = String(currentGalleryIndex + 1);
  if (totalNumEl) totalNumEl.textContent = String(activeGalleryCards.length);
}

function openLightbox(el) {
  updateActiveGalleryCards();
  var idx = activeGalleryCards.indexOf(el);
  if (idx !== -1) {
    showGalleryImageAtIndex(idx);
    var dialog = document.getElementById('photo-lightbox');
    if (dialog) {
      try {
        if (typeof dialog.showModal === 'function') {
          dialog.showModal();
        } else {
          dialog.setAttribute('open', 'true');
        }
      } catch (err) {
        dialog.setAttribute('open', 'true');
      }
      document.body.classList.add('modal-open');
    }
  } else {
    var imgSrc = el.getAttribute('data-img') || (el.querySelector('img') ? el.querySelector('img').src : '');
    var caption = el.getAttribute('data-caption') || '';
    var note = el.getAttribute('data-note') || '';
    openLightboxDirect(imgSrc, caption, note);
  }
}

function openLightboxDirect(imgSrc, caption, note) {
  var dialog = document.getElementById('photo-lightbox');
  var img = document.getElementById('lightbox-img');
  var captionEl = document.getElementById('lightbox-caption');
  var noteEl = document.getElementById('lightbox-note');
  var currentNumEl = document.getElementById('lightbox-counter-current');
  var totalNumEl = document.getElementById('lightbox-counter-total');
  if (!dialog || !img) return;

  img.src = imgSrc || '';
  if (captionEl) captionEl.textContent = caption || '';
  if (noteEl) noteEl.textContent = note || '';
  if (currentNumEl) currentNumEl.textContent = '1';
  if (totalNumEl) totalNumEl.textContent = '1';

  try {
    if (typeof dialog.showModal === 'function') {
      dialog.showModal();
    } else {
      dialog.setAttribute('open', 'true');
    }
  } catch (err) {
    dialog.setAttribute('open', 'true');
  }
  document.body.classList.add('modal-open');
}

function closeLightbox() {
  var dialog = document.getElementById('photo-lightbox');
  if (!dialog) return;
  try {
    if (typeof dialog.close === 'function') {
      dialog.close();
    } else {
      dialog.removeAttribute('open');
    }
  } catch (err) {
    dialog.removeAttribute('open');
  }
  document.body.classList.remove('modal-open');
}

document.addEventListener('click', function (e) {
  var copyBtn = e.target.closest('[data-copy-target]');
  if (copyBtn) {
    e.preventDefault();
    e.stopPropagation();
    var sel = copyBtn.getAttribute('data-copy-target');
    var targetEl = sel ? document.querySelector(sel) : null;
    if (targetEl) {
      var text = targetEl.textContent ? targetEl.textContent.trim() : '';
      if (text) {
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(text).catch(function () {});
        }
        copyBtn.classList.add('copied');
        setTimeout(function () {
          copyBtn.classList.remove('copied');
        }, 1800);
      }
    }
    return;
  }

  var partTrigger = e.target.closest('[data-action="open-part-dialog"], [data-action="open-video-dialog"], .check-row-item, .card-inspect-btn, .action-dialog-btn, .key-finding-interactive-card, .tyre-modern-card, .video-card');
  if (partTrigger) {
    e.preventDefault();
    openPartDialog(partTrigger);
    return;
  }

  var photoTrigger = e.target.closest('[data-action="open-photo-dialog"]');
  if (photoTrigger) {
    e.preventDefault();
    openPhotoFromDialog();
    return;
  }

  var closeBtn = e.target.closest('[data-action="close-part-dialog"]') || e.target.closest('#part-detail-dialog .dialog-close-btn');
  if (closeBtn) {
    e.preventDefault();
    closePartDialog();
    return;
  }

  var lbClose = e.target.closest('[data-action="close-lightbox"]') || e.target.closest('#photo-lightbox .lightbox-close-btn');
  if (lbClose) {
    e.preventDefault();
    closeLightbox();
    return;
  }

  var lbPrev = e.target.closest('[data-action="lightbox-prev"]');
  if (lbPrev) {
    e.preventDefault();
    showGalleryImageAtIndex(currentGalleryIndex - 1);
    return;
  }

  var lbNext = e.target.closest('[data-action="lightbox-next"]');
  if (lbNext) {
    e.preventDefault();
    showGalleryImageAtIndex(currentGalleryIndex + 1);
    return;
  }

  var lbDialog = document.getElementById('photo-lightbox');
  if (e.target === lbDialog) {
    closeLightbox();
    return;
  }

  var photoBox = e.target.closest('[data-action="open-lightbox"], .part-photo-box, .gallery-masonry-card, .gallery-photo-card');
  if (photoBox && !photoBox.closest('#part-detail-dialog') && !photoBox.closest('.key-finding-interactive-card')) {
    e.preventDefault();
    openLightbox(photoBox);
    return;
  }
});

// Keyboard support: Enter / Space triggers active item, Escape closes modals, Arrow keys browse lightbox
document.addEventListener('keydown', function (e) {
  var lbDialog = document.getElementById('photo-lightbox');
  var isLbOpen = lbDialog && (lbDialog.open || lbDialog.hasAttribute('open'));

  if (e.key === 'Escape') {
    closePartDialog();
    closeLightbox();
    if (typeof closeScoringModal === 'function') closeScoringModal();
  } else if (isLbOpen && (e.key === 'ArrowRight' || e.key === 'ArrowLeft')) {
    e.preventDefault();
    var isRtl = document.documentElement.getAttribute('dir') === 'rtl';
    if ((e.key === 'ArrowRight' && !isRtl) || (e.key === 'ArrowLeft' && isRtl)) {
      showGalleryImageAtIndex(currentGalleryIndex + 1);
    } else {
      showGalleryImageAtIndex(currentGalleryIndex - 1);
    }
  } else if (e.key === 'Enter' || e.key === ' ') {
    var active = document.activeElement;
    if (active && active.matches('[data-action="open-part-dialog"], [data-action="open-video-dialog"], .check-row-item, .card-inspect-btn, .action-dialog-btn, .key-finding-interactive-card, .tyre-modern-card, .video-card')) {
      e.preventDefault();
      openPartDialog(active);
    } else if (active && active.matches('.gallery-masonry-card, .gallery-photo-card')) {
      e.preventDefault();
      openLightbox(active);
    } else if (active && active.matches('[data-action="open-photo-dialog"]')) {
      e.preventDefault();
      openPhotoFromDialog();
    }
  }
});

document.addEventListener('DOMContentLoaded', function () {
  // Smooth count-up animation for the prominent score percentage
  var scoreEl = document.querySelector('.score-large-number');
  var reduceMotion = window.matchMedia
    && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (scoreEl && !reduceMotion) {
    var rawText = scoreEl.textContent || '';
    var match = rawText.match(/(\d+)/);
    if (match) {
      var targetNum = parseInt(match[1], 10);
      var current = 0;
      var step = Math.max(1, Math.round(targetNum / 28));
      var timer = setInterval(function () {
        current += step;
        if (current >= targetNum) {
          current = targetNum;
          clearInterval(timer);
        }
        scoreEl.textContent = current + '%';
      }, 30);
    }
  }

  // One-Click Instant Checklist Filter (All, Passed, Attention, Failed)
  var checkFilterButtons = document.querySelectorAll('[data-checklist-filter]');
  var checkAccordions = document.querySelectorAll('.category-accordion');

  checkFilterButtons.forEach(function (btn) {
    btn.addEventListener('click', function () {
      checkFilterButtons.forEach(function (b) { b.classList.remove('active'); });
      btn.classList.add('active');
      var filter = btn.getAttribute('data-checklist-filter');

      checkAccordions.forEach(function (acc) {
        var rows = acc.querySelectorAll('.check-row-item');
        var visibleCount = 0;

        rows.forEach(function (row) {
          var res = row.getAttribute('data-result');
          var matches = (filter === 'ALL' || res === filter);
          if (matches) {
            row.style.display = '';
            visibleCount++;
          } else {
            row.style.display = 'none';
          }
        });

        if (visibleCount > 0) {
          acc.style.display = '';
          if (filter !== 'ALL') {
            acc.open = true;
          }
        } else {
          acc.style.display = 'none';
        }
      });
    });
  });

  // Showcase Category Filter (Tabs: All, Exterior, Interior, Mechanical, Imperfections, Underbody)
  var galleryFilterButtons = document.querySelectorAll('[data-gallery-filter], .gallery-tab');
  var galleryCards = document.querySelectorAll('.gallery-masonry-card, .gallery-photo-card');

  galleryFilterButtons.forEach(function (btn) {
    btn.addEventListener('click', function () {
      galleryFilterButtons.forEach(function (b) {
        b.classList.remove('active');
        b.classList.remove('tab-active');
      });
      btn.classList.add('active');
      btn.classList.add('tab-active');
      var filter = btn.getAttribute('data-gallery-filter');

      galleryCards.forEach(function (card) {
        var cardCat = card.getAttribute('data-category');
        if (filter === 'all' || cardCat === filter) {
          card.style.display = '';
        } else {
          card.style.display = 'none';
        }
      });
      updateActiveGalleryCards();
    });
  });
  updateActiveGalleryCards();

  // Visual Diagnostic Sector Filter Tabs
  var diagFilterButtons = document.querySelectorAll('.visual-filter-bar .filter-chip');
  var diagCards = document.querySelectorAll('.visual-part-card');

  diagFilterButtons.forEach(function (btn) {
    btn.addEventListener('click', function () {
      diagFilterButtons.forEach(function (b) { b.classList.remove('active'); });
      btn.classList.add('active');
      var filter = btn.getAttribute('data-filter');

      diagCards.forEach(function (card) {
        var cardStatus = card.getAttribute('data-status');
        if (filter === 'all' || cardStatus === filter) {
          card.style.display = '';
        } else {
          card.style.display = 'none';
        }
      });
    });
  });

  // Interactive Exterior Damage Map Zone Switcher
  function selectDamageZone(zoneId) {
    if (!zoneId) return;
    var allZoneBtns = document.querySelectorAll('.damage-zone-btn');
    var allHotspots = document.querySelectorAll('.zone-svg-hotspot');
    var allPanels = document.querySelectorAll('.damage-zone-detail-panel');

    allZoneBtns.forEach(function (btn) {
      if (btn.getAttribute('data-zone-id') === zoneId) {
        btn.classList.add('active');
      } else {
        btn.classList.remove('active');
      }
    });

    var allMapParts = document.querySelectorAll('.vehicle-map-part[data-zone-id]');
    allMapParts.forEach(function (part) {
      if (part.getAttribute('data-zone-id') === zoneId) {
        part.classList.add('map-part-selected');
      } else {
        part.classList.remove('map-part-selected');
      }
    });

    allPanels.forEach(function (panel) {
      if (panel.getAttribute('data-zone-panel') === zoneId) {
        panel.classList.add('active');
      } else {
        panel.classList.remove('active');
      }
    });
  }

  var allHotspots = document.querySelectorAll('.zone-svg-hotspot');
  allHotspots.forEach(function (spot) {
    spot.classList.remove('is-active-pin');
  });

  var damageZoneBtns = document.querySelectorAll('.damage-zone-btn');
  damageZoneBtns.forEach(function (btn) {
    btn.addEventListener('click', function () {
      var zoneId = btn.getAttribute('data-zone-id');
      selectDamageZone(zoneId);
    });
  });

  var mapParts = document.querySelectorAll('.vehicle-map-part[data-zone-id]');
  mapParts.forEach(function (part) {
    part.addEventListener('click', function () {
      selectDamageZone(part.getAttribute('data-zone-id'));
    });
    part.addEventListener('keydown', function (e) {
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault();
        selectDamageZone(part.getAttribute('data-zone-id'));
      }
    });
  });

  // Sticky Nav Active Link ScrollSpy & Smooth Scroll
  var navLinks = document.querySelectorAll('.report-nav .report-nav-chip, .quick-nav-bar .nav-chip, .report-sticky-nav .sticky-nav-pill');
  var mainSections = document.querySelectorAll('main > section[id]');

  // Smooth scroll to target section when clicking nav chip
  navLinks.forEach(function (link) {
    link.addEventListener('click', function (e) {
      var href = link.getAttribute('href');
      if (href && href.startsWith('#')) {
        var targetSection = document.querySelector(href);
        if (targetSection) {
          e.preventDefault();
          targetSection.scrollIntoView({ behavior: 'smooth', block: 'start' });
        }
      }
    });
  });

  if (window.IntersectionObserver && navLinks.length > 0 && mainSections.length > 0) {
    var observer = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting) {
          var id = entry.target.getAttribute('id');
          navLinks.forEach(function (link) {
            var href = link.getAttribute('href');
            if (href === '#' + id) {
              link.classList.add('active');
              // Horizontally scroll the nav bar ONLY without moving the window!
              var navBar = link.closest('.quick-nav-bar');
              if (navBar) {
                var targetLeft = link.offsetLeft - (navBar.clientWidth / 2) + (link.clientWidth / 2);
                navBar.scrollTo({ left: targetLeft, behavior: 'smooth' });
              }
            } else {
              link.classList.remove('active');
            }
          });
        }
      });
    }, { rootMargin: '-15% 0px -70% 0px' });

    mainSections.forEach(function (sec) {
      observer.observe(sec);
    });
  }

  // Public report language switch: reload with ?lang=<code>
  var languageSelect = document.getElementById('reportLanguageSelect');
  if (languageSelect) {
    languageSelect.addEventListener('change', function () {
      try {
        var url = new URL(window.location.href);
        url.searchParams.set('lang', languageSelect.value);
        window.location.assign(url.toString());
      } catch (e) {
        window.location.search = '?lang=' + encodeURIComponent(languageSelect.value);
      }
    });
  }

  // Report Share Buttons (Web Share API or Clipboard Copy)
  var shareBtns = document.querySelectorAll('#reportShareBtn, #mobileShareBtn');
  shareBtns.forEach(function (btn) {
    btn.addEventListener('click', function () {
      if (navigator.share) {
        navigator.share({
          title: document.title,
          url: window.location.href
        }).catch(function () {});
      } else if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(window.location.href).then(function () {
          btn.classList.add('copied');
          setTimeout(function () {
            btn.classList.remove('copied');
          }, 2000);
        }).catch(function () {});
      }
    });
  });

  // Sticky header shadow on scroll
  var header = document.querySelector('.report-header');
  if (header) {
    window.addEventListener('scroll', function () {
      if (window.scrollY > 12) {
        header.classList.add('scrolled');
      } else {
        header.classList.remove('scrolled');
      }
    }, { passive: true });
  }

  // Scoring modal open / close handlers
  document.addEventListener('click', function (e) {
    var openBtn = e.target.closest('[data-action="open-scoring-modal"]');
    if (openBtn) {
      var modal = document.getElementById('scoring-modal');
      if (modal && typeof modal.showModal === 'function') {
        modal.showModal();
      }
    }
    var closeBtn = e.target.closest('[data-action="close-scoring-modal"]');
    if (closeBtn) {
      var modal = document.getElementById('scoring-modal');
      if (modal && typeof modal.close === 'function') {
        modal.close();
      }
    }
  });

  // Clicking category bars in hero scrolls to and opens that category accordion
  var catBarLinks = document.querySelectorAll('.score-cat-bar-item');
  catBarLinks.forEach(function (link) {
    link.addEventListener('click', function (e) {
      var href = link.getAttribute('href');
      if (href && href.startsWith('#')) {
        var targetEl = document.querySelector(href);
        if (targetEl) {
          e.preventDefault();
          if (targetEl.tagName === 'DETAILS' && !targetEl.open) {
            targetEl.open = true;
          }
          targetEl.scrollIntoView({ behavior: 'smooth', block: 'start' });
        }
      }
    });
  });

  // Dialog backdrop click-to-close & Esc handling
  var partDialog = document.getElementById('part-detail-dialog');
  if (partDialog) {
    partDialog.addEventListener('click', function (e) {
      if (e.target === partDialog) {
        closePartDialog();
      }
    });
    partDialog.addEventListener('cancel', function () {
      closePartDialog();
    });
  }

  var scoringDialog = document.getElementById('scoring-modal');
  if (scoringDialog) {
    scoringDialog.addEventListener('click', function (e) {
      if (e.target === scoringDialog) {
        scoringDialog.close();
      }
    });
    scoringDialog.addEventListener('cancel', function () {
      scoringDialog.close();
    });
  }

  var photoDialog = document.getElementById('photo-lightbox');
  if (photoDialog) {
    photoDialog.addEventListener('click', function (e) {
      if (e.target === photoDialog) {
        closeLightbox();
      }
    });
    photoDialog.addEventListener('cancel', function () {
      closeLightbox();
    });
  }
});
