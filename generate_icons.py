#!/opt/homebrew/bin/python3
from PIL import Image
import sys

img_path = "/Users/emerson/metro-manila-ride/assets/UI/branding/Metro Manila Ride_ Skyline Drive.png"
img = Image.open(img_path)
orig_w, orig_h = img.size
print("Original:", orig_w, orig_h)

# navy background RGBA
navy = (10, 16, 32, 255)

sizes = [128, 256, 512, 1024]

for S in sizes:
    scale = S / orig_w
    new_w = S
    new_h = int(orig_h * scale)
    resized = img.resize((new_w, new_h), Image.LANCZOS)
    canvas = Image.new("RGBA", (S, S), navy)
    top = (S - new_h) // 2
    canvas.paste(resized, (0, top), resized)  # alpha mask
    out_path = f"/Users/emerson/metro-manila-ride/assets/UI/branding/app_icon_{S}.png"
    canvas.save(out_path, format="PNG")
    print(f"Saved {out_path}: {canvas.size}")

print("Done")