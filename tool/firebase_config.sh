#!/usr/bin/env bash
# Escribe los datos de Firebase de esta app para compilarla. No se guardan en el repositorio.
#   tool/firebase_config.sh       Android (res/values/firebase.xml)
#   tool/firebase_config.sh ios   iPhone (ios/Flutter/firebase_ios.json, para --dart-define-from-file)
set -euo pipefail
cd "$(dirname "$0")/.."
URL="https://zgpijrznvaskgcmauwxx.supabase.co/functions/v1/merchant-push?client_config="
if [ "${1:-android}" = ios ]; then
  SALIDA=ios/Flutter/firebase_ios.json
  if ! curl -fsS --retry 3 "${URL}ios" |
    jq -e '{IOS_FIREBASE_API_KEY: .apiKey, IOS_FIREBASE_APP_ID: .appId,
      IOS_FIREBASE_MESSAGING_SENDER_ID: .messagingSenderId, IOS_FIREBASE_PROJECT_ID: .projectId}
      | select(all(.[]; type == "string" and length > 0))' > "$SALIDA"; then
    # Sin configuración la app se compila igual y funciona sin avisos.
    echo '{}' > "$SALIDA"
    echo "::warning::Sin datos de Firebase para iPhone: esta compilación no recibirá avisos."
  fi
  exit 0
fi
curl -fsS --retry 3 --retry-all-errors "${URL}android" |
  jq -er '"<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<resources>\n" +
    ([["google_api_key", .apiKey], ["google_app_id", .appId], ["gcm_defaultSenderId", .messagingSenderId], ["project_id", .projectId]]
      | map("    <string name=\"\(.[0])\" translatable=\"false\">\(.[1])</string>") | join("\n")) + "\n</resources>"' \
  > android/app/src/main/res/values/firebase.xml
