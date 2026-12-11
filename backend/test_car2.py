import cv2
import logging


def main():
    logging.basicConfig(level=logging.INFO)
    from services.pipeline import ANPRPipeline

    pipeline = ANPRPipeline()
    img = cv2.imread('d:/SIH_2026/backend/data/sample_cars/car2.jpg')
    if img is None:
        img = cv2.imread('d:/SIH_2026/frontend/public/car2.jpg')

    results = pipeline.process_image(img, "TEST")
    print(results)


if __name__ == "__main__":
    main()
