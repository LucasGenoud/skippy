// Profile pictures are stored as a small square PNG the client crops and
// shrinks itself, so the server keeps no image library. Ported from
// `util/avatar_image.dart`.

/**
 * Side of the square a picture is stored at: sharp at the largest size the
 * app draws one (40 px) on a 4x screen, and small enough to keep in the
 * database.
 */
export const AVATAR_SIDE = 160;

/**
 * [image] cropped to its centre square and scaled to [AVATAR_SIDE], as PNG.
 * Null when the browser cannot read it as a picture.
 */
export async function squareAvatarPng(image: Blob): Promise<Blob | null> {
  try {
    const bitmap = await createImageBitmap(image);
    const side = Math.min(bitmap.width, bitmap.height);
    const canvas = document.createElement("canvas");
    canvas.width = AVATAR_SIDE;
    canvas.height = AVATAR_SIDE;
    const context = canvas.getContext("2d");
    if (!context || side === 0) {
      bitmap.close();
      return null;
    }
    context.imageSmoothingQuality = "high";
    context.drawImage(bitmap, (bitmap.width - side) / 2, (bitmap.height - side) / 2, side, side, 0, 0, AVATAR_SIDE, AVATAR_SIDE);
    bitmap.close();
    return await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, "image/png"));
  } catch {
    return null;
  }
}
