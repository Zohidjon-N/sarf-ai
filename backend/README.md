# Sarf AI backend

    sudo apt install python3-venv
    python3 -m venv .venv && source .venv/bin/activate
    pip install -r requirements.txt
    cp .env.example .env          # add GEMINI_API_KEY and APP_TOKEN
    uvicorn main:app --reload     # docs: http://127.0.0.1:8000/docs

For a phone on the same Wi-Fi add `--host 0.0.0.0` (set APP_TOKEN first; plain HTTP, so trusted networks only).

    curl -X POST localhost:8000/api/parse-text -H "X-App-Token: $TOKEN" \
      -H "Content-Type: application/json" \
      -d '{"text":"Bozordan 45 mingga meva, taksiga 20 ming berdim"}'

Offline test: `pip install httpx && python test_api.py`

## Accounts
Set `GOOGLE_CLIENT_ID` to enable Google Sign-In (see `../docs/GOOGLE_SIGN_IN.md`). Guests are separated by the
app's `X-Device-Id` header (16 to 64 characters). `curl` calls without it share one anonymous space.
Back up `sarf.db` before upgrading from v0.1.

## Privacy
Text, audio and images are sent to Google Gemini for parsing. On the free API tier Google may use them
to improve its products, so use a billing-enabled key for real users and state this in the app.
APP_TOKEN only gates access to the server. Use HTTPS outside your own machine.
