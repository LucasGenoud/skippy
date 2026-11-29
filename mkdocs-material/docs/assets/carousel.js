// Adds arrows, dots and arrow keys to every `.carousel` on the page. The
// strip itself scrolls and snaps without this script.
(function () {
  const ARROW_LEFT = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M15.4 7.4 14 6l-6 6 6 6 1.4-1.4L10.8 12z"/></svg>';
  const ARROW_RIGHT = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M10 6 8.6 7.4 13.2 12l-4.6 4.6L10 18l6-6z"/></svg>';

  function arrow(label, icon) {
    const button = document.createElement('button');
    button.type = 'button';
    button.className = 'carousel__arrow';
    button.setAttribute('aria-label', label);
    button.innerHTML = icon;
    return button;
  }

  function setUp(root) {
    const track = root.querySelector('.carousel__track');
    const slides = Array.from(track.children);
    if (slides.length < 2) {
      return;
    }

    const prev = arrow('Previous screenshot', ARROW_LEFT);
    const next = arrow('Next screenshot', ARROW_RIGHT);
    const dots = document.createElement('div');
    dots.className = 'carousel__dots';
    const controls = document.createElement('div');
    controls.className = 'carousel__controls';
    controls.append(prev, dots, next);
    root.append(controls);

    const dotFor = slides.map((slide, index) => {
      const dot = document.createElement('button');
      dot.type = 'button';
      dot.className = 'carousel__dot';
      const title = slide.querySelector('figcaption strong');
      dot.setAttribute('aria-label', title ? title.textContent : `Screenshot ${index + 1}`);
      dot.addEventListener('click', () => show(index));
      dots.append(dot);
      return dot;
    });

    // Slides at least half in view. A phone strip shows several at once.
    const visible = new Set();

    function first() {
      return visible.size ? Math.min(...visible) : 0;
    }

    function last() {
      return visible.size ? Math.max(...visible) : 0;
    }

    function show(index) {
      const target = slides[Math.max(0, Math.min(index, slides.length - 1))];
      track.scrollTo({ left: target.offsetLeft - slides[0].offsetLeft });
    }

    function refresh() {
      dotFor.forEach((dot, index) => {
        dot.setAttribute('aria-current', visible.has(index) ? 'true' : 'false');
      });
      prev.disabled = visible.has(0);
      next.disabled = visible.has(slides.length - 1);
    }

    const observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          const index = slides.indexOf(entry.target);
          if (entry.intersectionRatio >= 0.5) {
            visible.add(index);
          } else {
            visible.delete(index);
          }
        }
        refresh();
      },
      { root: track, threshold: [0, 0.5, 1] },
    );
    slides.forEach((slide) => observer.observe(slide));

    prev.addEventListener('click', () => show(first() - 1));
    next.addEventListener('click', () => show(last() + 1));
    track.addEventListener('keydown', (event) => {
      if (event.key === 'ArrowLeft') {
        event.preventDefault();
        show(first() - 1);
      } else if (event.key === 'ArrowRight') {
        event.preventDefault();
        show(last() + 1);
      }
    });
    refresh();
  }

  function setUpAll() {
    document.querySelectorAll('.carousel:not([data-ready])').forEach((root) => {
      root.dataset.ready = 'true';
      setUp(root);
    });
  }

  // Material's instant navigation swaps pages without a load event.
  if (window.document$) {
    window.document$.subscribe(setUpAll);
  } else {
    setUpAll();
  }
})();
