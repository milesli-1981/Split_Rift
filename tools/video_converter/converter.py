import cv2
import os
import sys
from rembg import remove
from PIL import Image
import numpy as np
from pathlib import Path
import json

def process_video(video_path, output_dir, sample_rate=1, remove_bg=False):
    """
    Extracts frames from video, removes background, and saves them.

    Args:
        video_path: Path to the input video.
        output_dir: Directory to save the frames.
        sample_rate: Every Nth frame to extract.
        remove_bg: Whether to remove the background using rembg.
    """
    video_name = Path(video_path).stem
    frames_dir = Path(output_dir) / video_name
    raw_dir = frames_dir / "raw"
    processed_dir = frames_dir / "processed"

    os.makedirs(raw_dir, exist_ok=True)
    os.makedirs(processed_dir, exist_ok=True)

    cap = cv2.VideoCapture(video_path)
    if not cap.isOpened():
        print(f"Error: Could not open video {video_path}")
        return

    count = 0
    frame_idx = 0
    processed_files = []

    print(f"Processing video: {video_path}")

    while True:
        ret, frame = cap.read()
        if not ret:
            break

        if count % sample_rate == 0:
            raw_filename = f"frame_{frame_idx:04d}.png"
            raw_path = raw_dir / raw_filename

            # Save raw frame
            cv2.imwrite(str(raw_path), frame)

            result_info = {
                "id": frame_idx,
                "raw": str(raw_path.relative_to(frames_dir)),
            }

            if remove_bg:
                # Convert BGR to RGB for PIL
                frame_rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
                pil_img = Image.fromarray(frame_rgb)

                # Remove background
                print(f"Removing background for frame {frame_idx}...")
                output_pil = remove(pil_img)

                processed_filename = f"frame_{frame_idx:04d}_transparent.png"
                processed_path = processed_dir / processed_filename
                output_pil.save(processed_path)

                result_info["processed"] = str(processed_path.relative_to(frames_dir))

            processed_files.append(result_info)
            frame_idx += 1

        count += 1

    cap.release()

    # Generate review HTML
    generate_review_html(frames_dir, processed_files)

    print(f"Finished processing. Review results at: {frames_dir / 'review.html'}")
    return frames_dir / "review.html"

def generate_review_html(base_dir, files_info):
    html_content = f"""
    <!DOCTYPE html>
    <html>
    <head>
        <title>Video to Sprite Review</title>
        <style>
            body {{ font-family: sans-serif; background: #1a1a1a; color: #eee; padding: 20px; }}
            .frame-container {{ display: flex; flex-wrap: wrap; gap: 20px; }}
            .frame-card {{ background: #333; padding: 10px; border-radius: 8px; }}
            .image-pair {{ display: flex; gap: 10px; }}
            .image-box {{ text-align: center; }}
            img {{ max-width: 200px; height: auto; border: 1px solid #555; background-image:
                linear-gradient(45deg, #444 25%, transparent 25%),
                linear-gradient(-45deg, #444 25%, transparent 25%),
                linear-gradient(45deg, transparent 75%, #444 75%),
                linear-gradient(-45deg, transparent 75%, #444 75%);
                background-size: 20px 20px;
                background-position: 0 0, 0 10px, 10px -10px, -10px 0px; }}
            h2 {{ color: #00d1ff; }}
        </style>
    </head>
    <body>
        <h2>Review: {base_dir.name}</h2>
        <div class="frame-container">
    """

    for info in files_info:
        html_content += f"""
            <div class="frame-card">
                <div>Frame {info['id']}</div>
                <div class="image-pair">
                    <div class="image-box">
                        <img src="{info['raw']}" title="Original">
                        <div>Original</div>
                    </div>
                    <div class="image-box">
                        <img src="{info.get('processed', '')}" title="Transparent">
                        <div>Transparent</div>
                    </div>
                </div>
            </div>
        """

    html_content += """
        </div>
    </body>
    </html>
    """

    with open(base_dir / "review.html", "w", encoding="utf-8") as f:
        f.write(html_content)

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python converter.py <video_path> [sample_rate]")
        sys.exit(1)

    video_path = sys.argv[1]
    sample_rate = int(sys.argv[2]) if len(sys.argv) > 2 else 5 # Default to every 5th frame for speed

    output_base = "output_frames"
    process_video(video_path, output_base, sample_rate=sample_rate)
