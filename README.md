# StyleAI: AI-Based Outfit Recommendation and 2D Virtual Try-On

A mobile application that recognizes clothing from photos, recommends outfits from the user's own wardrobe for the weather and upcoming events, and shows the chosen outfit on a person through diffusion-based 2D virtual try-on.

**Undergraduate graduation thesis, Zhejiang University of Technology (Jan – Jun 2026)**
Supervisor: Assoc. Prof. Huang Xianping · Final evaluation: **Excellent (优秀)**; advanced to the second-round Excellent Graduation Project defense
Author: Ahmed Husam Abdullah Abdulwali Ahmed (individual project)

<p>
  <img src="docs/screenshots/home.jpg" width="19%" alt="Home screen">
  <img src="docs/screenshots/add-clothing.jpg" width="19%" alt="Add clothing with AI recognition">
  <img src="docs/screenshots/recommendations.jpg" width="19%" alt="Outfit recommendations">
  <img src="docs/screenshots/tryon-hf-space.jpg" width="19%" alt="Virtual try-on">
  <img src="docs/screenshots/calendar.jpg" width="19%" alt="Calendar">
</p>

## Features

- **Digital wardrobe.** Photograph a garment and the app removes the background, rejects non-clothing images, and detects category, subcategory, style and dominant color.
- **Outfit recommendations.** Ranked outfits built from the user's own items, adapted to the weather, upcoming calendar events and personal preferences.
- **Wardrobe-gap analysis.** Lists missing essentials, with shopping suggestions.
- **2D virtual try-on.** Sequential multi-garment (full-outfit) try-on with IDM-VTON, run as asynchronous jobs with a fallback provider.
- **Planning.** Calendar-based outfit planning, saved outfits, local notifications and user feedback.

## Architecture

```mermaid
flowchart LR
    A[Flutter mobile app] -- REST / JSON --> B[FastAPI backend]
    A -- Auth, Firestore, Storage --> C[(Firebase)]
    B --> C
    B --> D[Clothing recognition<br/>Fashion-CLIP + K-Means]
    B --> E[Hybrid recommendation engine<br/>trained compatibility model + rules + preferences]
    B --> F[Virtual try-on<br/>IDM-VTON, async jobs + fallback]
    B --> G[Weather API]
```

All heavy AI inference runs on the server. The mobile app handles the UI, state management (Provider) and Firebase access.

## What I built, and what is integrated

| Component | Status |
|---|---|
| System design, FastAPI backend, Flutter app, Firebase data model | **Designed and implemented by me** |
| Recommendation engine: hybrid scoring, outfit generation and filtering, preference modeling, essentials analysis | **Designed and implemented by me** |
| Neural compatibility model (CompatibilityNet for item pairs, OutfitNet for whole outfits) | **Developed and trained by me** (see below) |
| Fashion-CLIP (zero-shot garment classification, 512-dim embeddings) | Pretrained model, integrated |
| IDM-VTON (diffusion-based virtual try-on) | Pretrained model, integrated through a Hugging Face Space or Replicate, with FASHN.ai as a fallback |

### Recommendation scoring

| Layer | Weight | Basis |
|---|---|---|
| Machine-learning compatibility | 40% | Trained compatibility networks on Fashion-CLIP embeddings (80% pairwise, 20% whole outfit) |
| Rules | 40% | Color harmony, style consistency, event formality, weather suitability |
| User preferences | 20% | Declared style preferences and feedback history |

### Compatibility model training

Full details are in [docs/compatibility-model-training-report.pdf](docs/compatibility-model-training-report.pdf).

- **Data:** the Polyvore Outfits dataset (`Marqo/polyvore` on Hugging Face) with 77,100 item pairs, balanced positive and negative, split 85% for training and 15% for validation.
- **Input:** 512-dimensional Fashion-CLIP image embeddings.
- **Training:** PyTorch, binary cross-entropy loss, Adam (learning rate 3e-4), cosine-annealing schedule, up to 80 epochs.
- **Result:** best validation accuracy **89.8%** on held-out item pairs.

## Results

Measured in the thesis on a physical iPhone 16e:

| Evaluation | Result |
|---|---|
| Clothing attribute recognition | **92.5%** accuracy (84.8% average confidence) |
| Recommendation filtering (29-item test wardrobe) | **93.8%** of 1,750 candidate outfits filtered out; 108 recommendations, average score 85.5/100 |
| Virtual try-on visual quality (15 raters, 1,125 ratings) | **4.17 / 5** mean; 75.7% rated Good or Excellent |
| Full-outfit try-on time | about **31 s** on average (requirement: under 5 minutes) |
| Functional testing | All test cases passed |

## Tech stack

**Mobile:** Flutter (Dart), Provider, Firebase Auth / Cloud Firestore / Cloud Storage, local notifications
**Backend:** Python, FastAPI, Uvicorn, Pydantic, Firebase Admin SDK
**AI:** PyTorch, Hugging Face Transformers (Fashion-CLIP), scikit-learn (K-Means), rembg, IDM-VTON

## Repository structure

```
backend/                 FastAPI server
  main.py                App entry point and routers
  app/api/               REST endpoints: auth, users, wardrobe, events, recommendations, weather, tryon
  app/ai/clothing_recognition/   Fashion-CLIP recognizer, validator, color detection
  app/ai/recommendation/         Hybrid engine, compatibility model, scoring, essentials
  app/services/          Business logic, including the try-on job pipeline
  .env.example           Required environment variables
mobile/                  Flutter application
  lib/features/          auth, home, wardrobe, recommendation, try_on, profile, settings
  lib/services/          API and Firebase services
docs/                    Training report, technical report, screenshots
```

## Running locally

### Backend

```bash
cd backend
python -m venv venv && source venv/bin/activate   # Python 3.10–3.12
pip install -r requirements.txt
cp .env.example .env    # then fill in your own keys
python main.py          # serves on http://localhost:8000 (API docs at /docs)
```

You also need:
- a Firebase service-account JSON file (Firebase console → Project settings → Service accounts), at the path set in `FIREBASE_CREDENTIALS_PATH`
- the trained weights in `backend/models/` (`compatibility_model.pt`). They are not included in this repository. Without them, the engine redistributes the machine-learning weight to the rule and preference layers.

### Mobile app

```bash
cd mobile
flutter pub get
flutterfire configure   # generates lib/firebase_options.dart for your own Firebase project
flutter run
```

Set `baseUrlDev` in `lib/core/constants/app_constants.dart` to your backend URL.

## Documents

- [Compatibility model training report](docs/compatibility-model-training-report.pdf)
- [Clothing recognition technical report](docs/clothing-recognition-technical-report.md)

## Acknowledgements

Fashion-CLIP, IDM-VTON and the Polyvore Outfits dataset belong to their respective authors and are used under their own licenses.
