/*
 * Eldmark devlog. Two jobs, both small:
 *
 *   1. On the blog pages (body.blog, written by tools/web/build_blog.py) it switches the language, fills
 *      the interface strings, filters the list by tag and loads the video player on click.
 *   2. On the landing page it fills #devlog-latest with the three latest posts of blog/latest.js.
 *
 * The posts carry both languages in the same file: the stylesheet shows the elements whose class
 * (lang-en / lang-es) matches the language of the document, which core.js keeps in <html lang>.
 */
(function () {
	'use strict';

	const E = window.Eldmark;
	if (!E) return;

	const isBlog = document.body.classList.contains('blog');
	const $ = (selector, root) => (root || document).querySelector(selector);
	const $$ = (selector, root) => Array.from((root || document).querySelectorAll(selector));

	/* On the landing page the English text is already in the markup and i18n.js harvests it. */
	const en = {
		'nav.skip': 'Skip to content',
		'nav.sections': 'Sections',
		'nav.devlog': 'Devlog',
		'nav.road': 'Roadmap',
		'nav.forge': 'Open source',
		'blog.eyebrow': 'Devlog',
		'blog.title': 'Building Eldmark in the open',
		'blog.lede': 'Every batch of work, written down while it is fresh: what changed, what the tests say, what is still missing, and the captures that show it. The video log lives here too.',
		'blog.list': 'Posts',
		'blog.filter': 'Filter by tag',
		'blog.filter.all': 'All',
		'blog.play': 'Play the video',
		'blog.video.note': 'The player only loads from YouTube when you press play.',
		'blog.frame': 'Eldmark devlog video on YouTube',
		'blog.prev': 'Previous',
		'blog.next': 'Next',
		'blog.more': 'More posts',
		'blog.back': 'Back to the devlog',
	};
	const es = {
		'nav.skip': 'Saltar al contenido',
		'nav.sections': 'Secciones',
		'nav.devlog': 'Devlog',
		'nav.road': 'Hoja de ruta',
		'nav.forge': 'Código abierto',
		'blog.eyebrow': 'Devlog',
		'blog.title': 'Construyendo Eldmark en abierto',
		'blog.lede': 'Cada lote de trabajo, escrito mientras está fresco: qué ha cambiado, qué dicen las pruebas, qué falta todavía y las capturas que lo enseñan. El vídeo log también vive aquí.',
		'blog.list': 'Entradas',
		'blog.filter': 'Filtrar por etiqueta',
		'blog.filter.all': 'Todas',
		'blog.play': 'Reproducir el vídeo',
		'blog.video.note': 'El reproductor solo se carga desde YouTube cuando pulsas play.',
		'blog.frame': 'Vídeo del devlog de Eldmark en YouTube',
		'blog.prev': 'Anterior',
		'blog.next': 'Siguiente',
		'blog.more': 'Más entradas',
		'blog.back': 'Volver al devlog',
	};
	E.addStrings(isBlog ? { en, es } : { es });

	/* ------------------------------------------------------------------ blog pages */
	if (isBlog) {
		const titleEn = document.title;
		const titleEs = document.documentElement.dataset.titleEs || titleEn;

		function syncLang() {
			$$('.lang-switch button').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.lang === E.lang)));
			document.title = E.lang === 'es' ? titleEs : titleEn;
		}
		/* No click sound here: the devlog has no sound toggle, and core.js looks for the sounds relative to
		   the page, which would be wrong at the depth of the blog pages. */
		$$('.lang-switch button').forEach((b) => b.addEventListener('click', () => E.setLang(b.dataset.lang)));
		E.on('lang', syncLang);
		E.applyI18n(document);
		syncLang();

		/* Tag filter of the list: the buttons carry data-tag, the cards carry data-tags */
		const tagBox = $('#blog-tags');
		const cards = $$('#blog-entries .blog-card');
		if (tagBox && cards.length) {
			tagBox.addEventListener('click', (event) => {
				const button = event.target.closest('button[data-tag]');
				if (!button) return;
				const tag = button.dataset.tag;
				$$('button[data-tag]', tagBox).forEach((b) => b.setAttribute('aria-pressed', String(b === button)));
				cards.forEach((card) => {
					const tags = card.dataset.tags ? card.dataset.tags.split(',') : [];
					card.hidden = tag !== 'all' && tags.indexOf(tag) === -1;
				});
			});
		}

		/* Click to load: nothing is requested from YouTube until the visitor presses play */
		const start = $('#post-video .devlog-start');
		if (start) {
			start.addEventListener('click', () => {
				const frame = document.createElement('iframe');
				const lang = E.lang === 'es' ? 'es' : 'en';
				frame.src = `https://www.youtube-nocookie.com/embed/${start.dataset.video}?autoplay=1&rel=0&hl=${lang}`;
				frame.title = E.t('blog.frame');
				frame.allow = 'autoplay; encrypted-media; picture-in-picture; fullscreen';
				frame.allowFullscreen = true;
				frame.referrerPolicy = 'strict-origin-when-cross-origin';
				$('#post-video').replaceChildren(frame);
				frame.focus();
			});
		}
	}

	/* ------------------------------------------------------------------ landing: latest posts */
	const latest = $('#devlog-latest');
	const feed = window.EldmarkBlog && window.EldmarkBlog.entries;
	if (latest && feed && feed.length) {
		function formatDate(iso) {
			const date = new Date(`${iso}T12:00:00Z`);
			try {
				return new Intl.DateTimeFormat(E.lang === 'es' ? 'es-ES' : 'en-GB', {
					day: 'numeric', month: 'short', year: 'numeric', timeZone: 'UTC',
				}).format(date);
			} catch (err) {
				return iso;
			}
		}

		function card(entry) {
			const link = document.createElement('a');
			link.className = 'blog-latest-card';
			link.href = entry.url;

			if (entry.cover) {
				const media = document.createElement('div');
				media.className = 'blog-latest-media';
				const img = document.createElement('img');
				img.src = entry.coverSm || entry.cover;
				if (entry.coverSm) {
					img.srcset = `${entry.coverSm} 720w, ${entry.cover} 1600w`;
					img.sizes = '(max-width: 900px) 100vw, 30vw';
				}
				img.alt = '';
				img.loading = 'lazy';
				media.appendChild(img);
				link.appendChild(media);
			}

			const meta = document.createElement('p');
			meta.className = 'blog-latest-meta';
			if (entry.number !== null && entry.number !== undefined) {
				const num = document.createElement('span');
				num.className = 'blog-num';
				num.textContent = `#${entry.number}`;
				meta.appendChild(num);
			}
			const time = document.createElement('time');
			time.dateTime = entry.date;
			time.textContent = formatDate(entry.date);
			meta.appendChild(time);
			link.appendChild(meta);

			const title = document.createElement('h3');
			title.textContent = entry.title[E.lang] || entry.title.en;
			link.appendChild(title);

			const summary = document.createElement('p');
			summary.textContent = entry.summary[E.lang] || entry.summary.en;
			link.appendChild(summary);
			return link;
		}

		function render() { latest.replaceChildren(...feed.map(card)); }
		E.on('lang', render);
		render();
	}
})();
