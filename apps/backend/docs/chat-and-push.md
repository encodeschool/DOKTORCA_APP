# Chat and notification setup

Chat is available to patients and doctors with an appointment relationship. Messages and
attachments are stored by the backend; attachments use the existing encrypted file store
and are returned only to one of the conversation participants. Photos and videos are
limited to 10 MB per attachment.

The authenticated `/api/v1/events` endpoint streams new messages and notifications to
open clients using server-sent events. Push delivery uses Firebase Cloud Messaging (FCM).
The app also shows sound/vibration alerts while it is open after notification permission
is granted.

## Configure remote push

Create one Firebase project with Android, iOS, and Web app registrations. Configure FCM
for that project and provide a Firebase Admin service-account JSON to the backend using
`FIREBASE_SERVICE_ACCOUNT_JSON`. Keep this private value in the deployment environment;
do not commit it or put it in a client build.

For web and admin builds, set:

- `VITE_FIREBASE_CONFIG` to the Firebase Web app's public config JSON.
- `VITE_FIREBASE_VAPID_KEY` to the Web Push certificate's public key.

The supplied Firebase project ID is `doktorca` and its messaging sender ID is
`682801846937`; include both in the Web app config JSON. The Web app's `apiKey`,
`appId`, and the VAPID public key are also required and were not supplied here.

For mobile builds, supply the matching Firebase app options as Dart defines:

- `FIREBASE_API_KEY`
- `FIREBASE_ANDROID_APP_ID`
- `FIREBASE_IOS_APP_ID`
- `FIREBASE_MESSAGING_SENDER_ID`
- `FIREBASE_PROJECT_ID`
- optionally `FIREBASE_STORAGE_BUCKET`

For iOS background notifications, enable the Push Notifications capability in Xcode and
upload an APNs authentication key to the Firebase project. Android notification permission
is requested at runtime on supported Android versions.

After changing web Firebase values, rebuild the web/admin images so Vite embeds the
public client configuration. Without both client configuration and the backend service
account, remote delivery is disabled; real-time events and foreground alerts still work
while the app is open.
