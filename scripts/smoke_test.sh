#!/usr/bin/env bash
# Quick check that the running stack works. Usage: ./scripts/smoke_test.sh [api-url]
# Needs the backend started with the dev profile (demo accounts). Requires curl.
API="${1:-http://localhost:8080/api/v1}"
PASS="${DEV_SEED_PASSWORD:-Passw0rd!dev}"
fail=0

check() {  # name, expected-substring, actual
  if [[ "$3" == *"$2"* ]]; then echo "PASS  $1"; else echo "FAIL  $1"; echo "      got: ${3:0:200}"; fail=1; fi
}
login() { curl -s "$API/auth/login" -H 'Content-Type: application/json' -d "{\"email\":\"$1\",\"password\":\"$PASS\"}" | sed -n 's/.*"accessToken":"\([^"]*\)".*/\1/p'; }

echo "Waiting for the API..."
for i in $(seq 1 40); do curl -sf "${API%/api/v1}/actuator/health" >/dev/null && break; sleep 3; done
check "health" '"status":"UP"' "$(curl -s "${API%/api/v1}/actuator/health")"

check "nearby doctors" 'distanceKm' "$(curl -s "$API/doctors/nearby?latitude=41.31&longitude=69.28&radius=10")"
check "nearby pharmacies" 'Pharmacy' "$(curl -s "$API/places/nearby?latitude=41.31&longitude=69.28&radius=10&type=PHARMACY")"
check "doctor profile" 'fullName' "$(curl -s "$API/doctors/1")"
check "protected endpoint needs login" '401' "$(curl -s -o /dev/null -w '%{http_code}' "$API/family")"

TOKEN=$(login demo@salomat.dev)
check "patient login" 'eyJ' "$TOKEN"
AUTH="Authorization: Bearer $TOKEN"
check "me" 'Aziza' "$(curl -s -H "$AUTH" "$API/users/me")"
check "family has self profile" 'SELF' "$(curl -s -H "$AUTH" "$API/family")"
check "health id" 'qrToken' "$(curl -s -H "$AUTH" "$API/health-id")"
check "journey" 'Consultation' "$(curl -s -H "$AUTH" "$API/journey")"

DAY=$(date -d '+2 day' +%F 2>/dev/null || date -v+2d +%F)
SLOT=$(curl -s "$API/doctors/1/slots?date=$DAY" | sed -n 's/^\["\([^"]*\)".*/\1/p')
check "free slot found" 'T' "$SLOT"
check "book appointment" 'CONFIRMED' "$(curl -s -H "$AUTH" -H 'Content-Type: application/json' "$API/appointments" -d "{\"doctorId\":1,\"startsAt\":\"$SLOT\",\"type\":\"IN_PERSON\"}")"
check "notification created" 'Appointment confirmed' "$(curl -s -H "$AUTH" "$API/notifications")"

DTOKEN=$(login doctor1@salomat.dev)
check "doctor login" 'eyJ' "$DTOKEN"
check "doctor sees appointment" 'CONFIRMED' "$(curl -s -H "Authorization: Bearer $DTOKEN" "$API/doctor/appointments")"
check "patient cannot use doctor portal" '403' "$(curl -s -o /dev/null -w '%{http_code}' -H "$AUTH" "$API/doctor/appointments")"

ATOKEN=$(login admin@salomat.dev)
check "admin stats" 'doctors' "$(curl -s -H "Authorization: Bearer $ATOKEN" "$API/admin/stats")"

echo; [[ $fail == 0 ]] && echo "All checks passed." || echo "Some checks failed."; exit $fail
