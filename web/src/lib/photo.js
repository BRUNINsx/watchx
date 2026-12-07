const SIDE = 384;

/** Center-crops a picked image to a small square JPEG data URL (same size the Android app keeps). */
export async function cropPhoto(file) {
  if (!file || !/^image\//.test(file.type || 'image/')) throw Error('Escolha uma imagem.');
  const url = URL.createObjectURL(file);
  try {
    const img = await new Promise((ok, bad) => {
      const i = new Image();
      i.onload = () => ok(i);
      i.onerror = () => bad(Error('Não foi possível abrir a imagem.'));
      i.src = url;
    });
    const w = img.naturalWidth, h = img.naturalHeight;
    const s = Math.min(w, h);
    const out = Math.min(SIDE, s);
    const c = document.createElement('canvas');
    c.width = c.height = out;
    const g = c.getContext('2d');
    g.imageSmoothingQuality = 'high';
    g.drawImage(img, (w - s) / 2, (h - s) / 2, s, s, 0, 0, out, out);
    return c.toDataURL('image/jpeg', 0.86);
  } finally {
    URL.revokeObjectURL(url);
  }
}

/** Opens the system photo picker (gallery on iPhone/Android) and resolves with the chosen file. */
export function pickImage() {
  return new Promise((ok) => {
    const i = document.createElement('input');
    i.type = 'file';
    i.accept = 'image/*';
    i.style.display = 'none';
    i.onchange = () => { ok(i.files?.[0] || null); i.remove(); };
    document.body.appendChild(i);
    i.click();
  });
}
