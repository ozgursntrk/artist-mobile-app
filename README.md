# Digi Vincent – Flutter app

Mini Project 4, EE 471. Talk with a digital Vincent van Gogh, let him paint, and send the
painting to the cloud.

| Button | What happens | Server |
|---|---|---|
| 🎤 Voice input | speech → text **on the phone** (`speech_to_text`, Android recognizer), the text appears in the chat input box | – |
| ➤ Send message | chat history → reply of *Digi Vincent* (SmolLM2-360M-Instruct); both messages appear in the chat output box | Backend server 1 (laptop, `http://192.168.x.x:5000`) |
| 🖌 Paint | prompt → 512×512 image (Stable Diffusion SD-Turbo) in the image output box | Backend server 1 |
| colorize | the painting → its **resolution** (`/get/resolution`) and a **grayscale** copy (`/convert/grayscale`) | Backend server 2 (Django on an Azure VM) |

*Use as prompt* under Vincent's replies copies his image idea into the prompt box.
The ⚙ button sets both server addresses (saved on the phone).

## Build

The APK is built by GitHub Actions (`.github/workflows/apk.yaml`): Actions → *Android APK* →
latest run → Artifacts → `digi-vincent-apk`. Locally: `flutter create --platforms=android .`,
`python tools/patch_android.py android`, `flutter run`.

Flutter 3.50+: Material widgets come from the `material_ui` package (as in Week 10).
