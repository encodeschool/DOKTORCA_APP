# doktorca mobile

## Activity tracking

The Health screen can read daily steps and recorded heart-rate samples from the
device health store. The app requests read-only access:

- Android uses Health Connect. The device must have Health Connect installed
  and set up; Android also asks for activity-recognition access.
- iOS uses HealthKit. The app requires the HealthKit capability and the
  `NSHealthShareUsageDescription` entry in `ios/Runner/Info.plist`.

The step goal uses the user's recent daily step average and rises gradually.
Height is used only for an approximate walking-distance estimate; BMI is
informational context and does not change the goal. The roadmap is general
activity guidance, not medical advice. Heart rate is read from existing device
records; this feature does not measure live pulse and needs a compatible sensor
or wearable to provide readings.

### Home-screen step widget

Android exposes the `StepCountWidgetProvider` app widget. iOS includes the
`StepCountWidget` WidgetKit extension. Both show the latest step count and goal
cached by the app. iOS signing profiles must enable HealthKit on the Runner
target and the `group.uz.encode.doktorca` App Group on both Runner and widget
targets.

Widget data refreshes when activity data is read in the app and when the app
returns to the foreground. Android may also refresh its cached widget view on
the system's widget schedule; iOS requests a WidgetKit timeline update. Neither
widget reads Health Connect or HealthKit in the background, so the count can be
stale until the app refreshes it.

Health records stay in the device health store and are not uploaded by this
tracking feature. Users can revoke access at any time in Android Health Connect
or iOS Health settings.
