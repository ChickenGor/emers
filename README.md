# EMERA: Emergency Medical & Evacuation Response Assistant

> **Empowering bystanders and saving lives during the critical "Golden Hour" through edge AI, multilingual NLP triage, and crowdsourced emergency tools.**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)](https://flutter.dev)
[![TensorFlow Lite](https://img.shields.io/badge/TFLite-On--Device_Vision-FF6F00?logo=tensorflow)](https://www.tensorflow.org/lite)
[![FastAPI](https://img.shields.io/badge/Backend-FastAPI-009688?logo=fastapi)](https://fastapi.tiangolo.com/)
[![Firebase](https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore-FFCA28?logo=firebase)](https://firebase.google.com/)
[![CI/CD](https://img.shields.io/badge/CI%2FCD-GitHub_Actions-2088FF?logo=github-actions)](https://github.com/ChickenGor/EMERS-Emergency_Medical_Response_Suite/actions)

---

## 🌟 Key Features

- 🔍 **On-Device Injury Scanner**: Real-time offline classification across 8 acute trauma classes (`Abrasions`, `Bruises`, `Burns`, `Cut`, `Ingrown Nails`, `Laceration`, `Snake Bite`, `Stab Wound`) running on edge TensorFlow Lite.
- 🗣️ **Multilingual Emergency Triage**: NLP severity assessment and conversational first-aid assistant trained on Malaysian slang (Manglish, Bahasa Pasar, Chinese dialects) with RAG retrieval.
- 🔄 **In-App OTA Auto-Updater**: Direct APK update delivery with background download progress without requiring Google Play Store.
- 🗺️ **Crowdsourced AED & Hospital Locator**: Live geospatial mapping of Automated External Defibrillators, medical centers, and emergency routing.
- 🚨 **One-Touch SOS & Medical ID**: Rapid alert dispatch with live GPS coordinates, ICE emergency contacts, and vital medical profile (blood group, allergies).

---

## 🏗️ System Architecture

```mermaid
graph TB
    subgraph "Mobile Client (Flutter / Dart)"
        UI[User Interface & HUD]
        CAM[Camera Viewfinder]
        TFLITE[On-Device TFLite Engine<br/>injury_model.tflite]
        UPDATER[In-App OTA Updater<br/>GitHub Releases API]
        GPS[Geolocation & Mapping]
    end

    subgraph "Backend AI & RAG Engine (FastAPI / Python)"
        API[FastAPI Gateway :8000]
        NORM[Slang Normalizer<br/>Malay / Manglish / Chinese]
        CLF[XLM-RoBERTa / TF-IDF<br/>Triage Classifier]
        RAG[Pinecone Vector Store &<br/>First-Aid Knowledge Base]
        LLM[GPT-4o-mini<br/>Dialect-Adaptive Responder]
    end

    subgraph "Cloud & External Services"
        FIREBASE[(Firebase Auth & Firestore)]
        GH_REL[GitHub Releases CDN]
    end

    CAM -->|Square Reticle 224x224| TFLITE
    TFLITE -->|Immediate Trauma Prediction| UI
    UI -->|Emergency Chat Query| API
    API --> NORM --> CLF
    CLF -->|Triage Level: RED / YELLOW / GREEN| RAG
    RAG --> LLM --> UI
    UI <--> FIREBASE
    UPDATER <-->|Check & Download APK| GH_REL
```

---

## 📁 Project Structure

```text
.
├── android/               # Native Android configuration & permissions
├── assets/
│   └── Models/            # Edge TFLite model & label dictionaries
├── backend_nlp/           # Python FastAPI backend & NLP training pipeline
│   ├── app.py             # FastAPI REST endpoints (/health, /triage, /chat)
│   ├── data/              # Malaysian emergency slang dataset splits (v2)
│   ├── knowledge_base/    # First-aid Markdown documents for RAG
│   ├── results/           # Confusion matrices, classification reports & plots
│   ├── src/               # Data loaders, feature extractors & XLM-RoBERTa
│   ├── slang_normalizer.py# Dialect & colloquial dictionary normalizer
│   └── triage_classifier.py# Production inference wrapper
├── lib/                   # Flutter mobile application codebase
│   ├── models/            # Data models (AED, Health, Admin)
│   ├── screens/           # UI Screens (Injury Scan, Triage Chat, SOS, Map)
│   ├── services/          # TFLite inference, Firestore, Notifications, OTA Updater
│   └── utils/             # API keys, theme configurations, formatters
├── pubspec.yaml           # Flutter dependencies and assets
└── README.md              # Project documentation
```

---

## 🚀 Getting Started

### Prerequisites
- **Flutter SDK**: `^3.24.0` or higher
- **Android Studio / Android SDK**: Platform-tools and API 34+
- **Python**: `3.10+`

---

### 1. Running the FastAPI NLP Backend

```bash
cd backend_nlp

# Create virtual environment
python -m venv venv
# Windows:
.\venv\Scripts\activate
# Linux/macOS:
source venv/bin/activate

# Install dependencies
pip install -r requirements.txt

# Start API server
python -m uvicorn app:app --host 0.0.0.0 --port 8000 --reload
```

Server endpoints will be active on `http://localhost:8000`:
- **Health Check**: `GET /health`
- **Triage Assessment**: `POST /triage`
- **Dialect Conversational First-Aid**: `POST /chat`

---

### 2. Running the Flutter Mobile App

1. Ensure your Android device is connected via USB with **USB Debugging** enabled, or start an Android emulator.
2. In `lib/utils/api_keys.dart`, ensure `ragApiUrl` matches your host computer's local IP address (e.g. `http://192.168.0.4:8000`).
3. Run the app:

```bash
# Install dependencies
flutter pub get

# Run on connected Android device
flutter run
```

---

## 📡 API Reference

### 1. `POST /triage`
Evaluates natural language emergency descriptions and classifies triage severity.

**Request:**
```json
{
  "question": "kaki patah darah keluar banyak sangat tolong"
}
```

**Response:**
```json
{
  "status": "success",
  "question": "kaki patah darah keluar banyak sangat tolong",
  "triage": {
    "normalized_query": "kaki patah darah keluar banyak sangat tolong",
    "triage_level": "RED",
    "is_critical": true,
    "confidence": 0.94
  }
}
```

---

### 2. `POST /chat`
Generates dialect-matched, step-by-step first-aid guidance with urgent clinical warnings for RED triages.

**Request:**
```json
{
  "question": "member aku rebah x sedar diri kat mamak"
}
```

**Response:**
```json
{
  "status": "success",
  "triage_level": "RED",
  "is_critical": true,
  "response": "⚠️ [MERS 999 RED ALERT: CALL 999 SEKARANG]\n1. Periksa pernafasan mangsa...\n2. Jika tiada nafas, mulakan CPR tekan dada 100-120 kali seminit..."
}
```

---

## 🛡️ License & Academic Disclosure

Developed as an academic Final Year Project (FYP) for Emergency Medical Response optimization during the Golden Hour. All triage advice is designed as assistive bystander first-aid and does not substitute certified paramedic intervention. Always call **999** in life-threatening emergencies.

