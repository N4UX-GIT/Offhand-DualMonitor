// The links still open the originals if dialogs or scripts are unavailable.
(() => {
    const photos = [...document.querySelectorAll('a[data-photo]')];
    const viewer = document.querySelector('#photo-viewer');
    if (!photos.length || !viewer?.showModal) return;

    const image = viewer.querySelector('img');
    const caption = viewer.querySelector('figcaption');
    let index = 0;

    function display(offset) {
        index = (index + offset + photos.length) % photos.length;
        const link = photos[index];
        image.alt = link.querySelector('img')?.alt || link.dataset.caption;
        image.src = link.dataset.picture;
        caption.textContent = (index + 1) + ' / ' + photos.length + '  ·  ' + link.dataset.caption;
    }
    photos.forEach((link, i) => {
        link.dataset.picture = link.getAttribute('href');
        link.href = '#photo-viewer';
        link.setAttribute('aria-haspopup', 'dialog');
        link.addEventListener('click', event => {
            if (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey || event.button) return;
            event.preventDefault();
            index = i;
            display(0);
            viewer.showModal();
        });
    });
    viewer.querySelector('.photo-prev').addEventListener('click', () => display(-1));
    viewer.querySelector('.photo-next').addEventListener('click', () => display(1));
    viewer.querySelector('.photo-close').addEventListener('click', () => viewer.close());
    viewer.addEventListener('keydown', event => {
        if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
        if (event.key === 'ArrowLeft' || event.key === 'ArrowRight') {
            event.preventDefault();
            display(event.key === 'ArrowLeft' ? -1 : 1);
        }
    });
    viewer.addEventListener('click', event => {
        if (event.target !== viewer) return;
        const box = viewer.getBoundingClientRect();
        if (event.clientX < box.left || event.clientX > box.right ||
            event.clientY < box.top || event.clientY > box.bottom) viewer.close();
    });
})();
